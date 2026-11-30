use strict;
use warnings;
use File::Spec;
use File::Temp qw(tempfile);
use FindBin;
use Test::More;
use lib File::Spec->catdir($FindBin::Bin, '..', 'lib');
use GenAppTest qw(repo_root run_command);

my $browser = $ENV{GENAPP_LOGIN_BROWSER};
plan skip_all => 'Set GENAPP_LOGIN_BROWSER to a Chrome executable for the login-form test' unless $browser;
my $repo = repo_root(File::Spec->catdir($FindBin::Bin, '..'));
my ($fh, $script) = tempfile('ui2-login-reset-XXXX', SUFFIX => '.py', TMPDIR => 1, UNLINK => 1);
print {$fh} <<'PYTHON';
import sys
from email.parser import BytesParser
from email.policy import default
from pathlib import Path
from urllib.parse import urlsplit

from playwright.sync_api import expect, sync_playwright

runtime = Path(sys.argv[1], "languages/ui2/add/js/ui2.js")
posts = []

def serve(route):
    request = route.request
    path = urlsplit(request.url).path
    if path == "/fixture/ui2/":
        route.fulfill(content_type="text/html", body='<body><script src="ui2.js"></script></body>')
    elif path == "/fixture/ui2/ui2.js":
        route.fulfill(content_type="application/javascript", path=runtime)
    elif path == "/fixture/ajax/sys_config/sys_status.php":
        route.fulfill(json={"_logon": ""})
    elif path == "/fixture/ajax/sys_config/sys_login.php" and request.method == "POST":
        header = "Content-Type: " + request.headers["content-type"] + "\r\n\r\n"
        parts = BytesParser(policy=default).parsebytes(header.encode() + request.post_data_buffer)
        fields = {part.get_param("name", header="content-disposition"): part.get_content()
                  for part in parts.iter_parts()}
        posts.append(fields)
        if len(posts) == 1:
            route.fulfill(json={"error": "Mail unavailable"})
        elif "forgotpassword" in fields:
            route.fulfill(json={"status": "Check your registered email address"})
        else:
            route.fulfill(json={"error": "Fixture login received"})
    else:
        route.abort()

with sync_playwright() as playwright:
    browser = playwright.chromium.launch(executable_path=sys.argv[2], headless=True)
    page = browser.new_page()
    page.route("**/*", serve)
    page.goto("https://ui2.invalid/fixture/ui2/?_switch=fixture-switch")
    form = page.locator(".ui2-login-form")
    user = form.locator("[name=userid]")
    password = form.locator("[name=password]")
    eye = form.locator(".ui2-password-toggle")
    forgot = form.get_by_role("checkbox", name="Forgot password")
    submit = form.locator("button[type=submit]")
    status = form.locator("#ui2-login-status")

    user.fill("fixture_user")
    forgot.check()
    submit.click()
    assert not password.evaluate("input => input.validity.valueMissing"), "reset still requires the old password"
    expect(status).to_have_text("Mail unavailable")
    expect(forgot).to_be_checked()
    expect(password).to_be_disabled()
    expect(eye).to_be_disabled()
    expect(submit).to_have_text("Request password reset")
    assert len(posts) == 1

    forgot.uncheck()
    expect(password).to_be_enabled()
    expect(eye).to_be_enabled()
    expect(submit).to_have_text("Login")
    for invalid in ("", "short"):
        password.fill(invalid)
        submit.click()
        assert not password.evaluate("input => input.checkValidity()")
    password.fill("disposable-password")
    eye.click()
    forgot.check()
    expect(password).to_have_value("")
    expect(password).to_have_attribute("type", "password")
    for invalid in ("", "12"):
        user.fill(invalid)
        submit.click()
        assert not user.evaluate("input => input.checkValidity()")
    assert len(posts) == 1

    user.fill("fixture_user")
    submit.click()
    expect(status).to_have_text("Check your registered email address")
    assert len(posts) == 2
    for fields in posts:
        assert fields["userid"] == "fixture_user" and fields["forgotpassword"] == "on"
        assert "password" not in fields
        assert fields["_window"] and fields["_switch"] == "fixture-switch"
    expect(forgot).not_to_be_checked()
    expect(user).to_have_value("fixture_user")
    expect(password).to_be_focused()
    expect(password).to_have_value("")
    expect(eye).to_be_enabled()
    expect(submit).to_have_text("Login")
    submit.click()
    assert password.evaluate("input => input.validity.valueMissing")
    password.fill("disposable-password")
    password.press("Enter")
    expect(status).to_have_text("Fixture login received")
    assert len(posts) == 3 and posts[-1]["password"] == "disposable-password"
    assert "forgotpassword" not in posts[-1]
    browser.close()
PYTHON
close $fh or die $!;
my ($status, $output) = run_command(
    cwd => $repo,
    cmd => [$ENV{GENAPP_BROWSER_PYTHON} || 'python3', $script, $repo, $browser],
);
is($status, 0, 'UI2 validates and submits the appropriate fields for reset and login') or diag($output);
done_testing();
