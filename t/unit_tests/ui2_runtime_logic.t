use strict;
use warnings;

use File::Spec;
use File::Temp qw(tempfile);
use FindBin;
use Test::More;

use lib File::Spec->catdir( $FindBin::Bin, '..', 'lib' );
use GenAppTest qw(repo_root);

my $repo_root = repo_root( File::Spec->catdir( $FindBin::Bin, '..' ) );
my ( $fh, $script ) = tempfile( 'ui2-runtime-logic-XXXX', SUFFIX => '.js', TMPDIR => 1, UNLINK => 1 );

print {$fh} <<"JS";
const assert = require("assert");
const fs = require("fs");
const path = require("path");
const vm = require("vm");

async function runRuntimeChecks() {
const repoRoot = "$repo_root";
const surfaceSource = fs.readFileSync(path.join(repoRoot, "languages/ui2/add/js/plotly-surface.js"), "utf8");
const layoutSource = fs.readFileSync(path.join(repoRoot, "languages/ui2/add/js/plotly-layout.js"), "utf8");
const presentationSource = fs.readFileSync(path.join(repoRoot, "languages/ui2/add/js/plot-presentation.js"), "utf8");
let source = fs.readFileSync(path.join(repoRoot, "languages/ui2/add/js/ui2.js"), "utf8");
source = source.replace(/\\n  init\\(\\);\\n\\}\\(\\)\\);\\s*\$/, "\\n}());\\n");

function createNode(tag) {
  const classes = new Set();
  const listeners = new Map();
  const normalizedTag = String(tag || "div").toLowerCase();
  function syncClassesFromName() {
    String(node.className || "").split(/\\s+/).filter(Boolean).forEach((name) => classes.add(name));
  }
  const node = {
    tagName: String(tag || "div").toUpperCase(),
    attributes: {},
    dataset: {},
    style: {},
    children: [],
    className: "",
    isConnected: true,
    classList: {
      add(...names) {
        syncClassesFromName();
        names.filter(Boolean).forEach((name) => classes.add(name));
        node.className = Array.from(classes).join(" ");
      },
      remove(...names) {
        syncClassesFromName();
        names.forEach((name) => classes.delete(name));
        node.className = Array.from(classes).join(" ");
      },
      contains(name) {
        syncClassesFromName();
        return classes.has(name);
      },
      toggle(name, force) {
        syncClassesFromName();
        if (force === true || (force == null && !classes.has(name))) {
          classes.add(name);
        } else {
          classes.delete(name);
        }
        node.className = Array.from(classes).join(" ");
        return classes.has(name);
      }
    },
    appendChild(child) {
      child.parentNode = this;
      this.children.push(child);
      return child;
    },
    removeChild(child) {
      const index = this.children.indexOf(child);
      if (index >= 0) {
        this.children.splice(index, 1);
        child.parentNode = null;
      }
      return child;
    },
    append(...children) {
      children.forEach((child) => {
        child.parentNode = this;
        this.children.push(child);
      });
    },
    remove() {
      if (!this.parentNode) {
        return;
      }
      this.parentNode.children = this.parentNode.children.filter((child) => child !== this);
      this.parentNode = null;
    },
    addEventListener(type, listener) {
      if (!listeners.has(type)) listeners.set(type, new Set());
      listeners.get(type).add(listener);
    },
    removeEventListener(type, listener) {
      listeners.get(type)?.delete(listener);
    },
    dispatchEvent(event) {
      if (!event.target) event.target = this;
      event.currentTarget = this;
      (listeners.get(event.type) || []).forEach((listener) => listener.call(this, event));
      if (event.bubbles && !event.cancelBubble && this.parentNode) {
        this.parentNode.dispatchEvent(event);
      }
      return !event.defaultPrevented;
    },
    focus() {
      this.focused = true;
      document.activeElement = this;
    },
    checkValidity() {
      if (this.readOnly) {
        this.validationMessage = "";
        return true;
      }
      if (this.required && !String(this.value || "").trim()) {
        this.validationMessage = "Please fill out this field.";
        return false;
      }
      this.validationMessage = "";
      return true;
    },
    querySelector(selector) {
      return querySelectorFrom(this, selector);
    },
    querySelectorAll(selector) {
      return querySelectorAllFrom(this, selector);
    },
    closest(selector) {
      let current = this;
      while (current) {
        if (matchesSelector(current, selector)) {
          return current;
        }
        current = current.parentNode || null;
      }
      return null;
    },
    setAttribute(name, value) {
      this.attributes[name] = String(value);
    },
    removeAttribute(name) {
      delete this.attributes[name];
    },
    getAttribute(name) {
      return Object.prototype.hasOwnProperty.call(this.attributes, name) ? this.attributes[name] : null;
    },
    set innerHTML(value) {
      this._html = String(value || "");
    },
    get innerHTML() {
      return this._html || "";
    },
    set textContent(value) {
      this._text = String(value || "");
    },
    get textContent() {
      if (this._text != null) {
        return this._text;
      }
      return String(this._html || "").replace(/<[^>]*>/g, "");
    },
    get innerText() {
      return this.textContent;
    },
    get lastElementChild() {
      return this.children.length ? this.children[this.children.length - 1] : null;
    },
    get parentElement() {
      return this.parentNode || null;
    },
    get rows() {
      return this.tagName === "TBODY" || this.tagName === "TABLE"
        ? this.children.filter((child) => child.tagName === "TR")
        : undefined;
    },
    deleteRow(index) {
      const rows = this.rows || [];
      const row = rows[index];
      if (row) {
        this.removeChild(row);
      }
    }
  };
  if (normalizedTag === "template") {
    node.content = createNode("fragment");
  }
  return node;
}

function querySelectorFrom(root, selector) {
  return querySelectorAllFrom(root, selector)[0] || null;
}

function querySelectorAllFrom(root, selector) {
  const selectors = String(selector || "").split(",").map((item) => item.trim()).filter(Boolean);
  const results = [];
  if (selectors.length === 1 && /\\s+/.test(selectors[0])) {
    const parts = selectors[0].split(/\\s+/).filter(Boolean);
    let scopes = [root];
    parts.forEach((part) => {
      scopes = scopes.flatMap((scope) => querySelectorAllFrom(scope, part));
    });
    return scopes;
  }
  function walk(node) {
    (node.children || []).forEach((child) => {
      if (selectors.some((item) => matchesSelector(child, item))) {
        results.push(child);
      }
      walk(child);
    });
  }
  walk(root);
  return results;
}

function matchesSelector(node, selector) {
  if (!node || !selector) {
    return false;
  }
  if (selector.startsWith("#")) {
    return node.id === selector.slice(1);
  }
  const typedInput = /^input\\[type="([^"]+)"\\]\$/.exec(selector);
  if (typedInput) {
    return node.tagName === "INPUT" && String(node.type || "").toLowerCase() === typedInput[1].toLowerCase();
  }
  const compound = new RegExp('^([A-Za-z][A-Za-z0-9_-]*)?(\\\\.[A-Za-z0-9_-]+)?\\\\[data-([A-Za-z0-9_-]+)(?:="([^"]*)")?\\\\]\$').exec(selector);
  if (compound) {
    const [, tag, className, dataName, expected] = compound;
    if (tag && node.tagName !== tag.toUpperCase()) {
      return false;
    }
    if (className && !String(node.className || "").split(/\\s+/).includes(className.slice(1))) {
      return false;
    }
    const key = dataName.replace(/-([a-z])/g, (_, char) => char.toUpperCase());
    if (!Object.prototype.hasOwnProperty.call(node.dataset || {}, key)) {
      return false;
    }
    return expected == null || String(node.dataset[key]) === expected;
  }
  if (selector.startsWith(".")) {
    return String(node.className || "").split(/\\s+/).includes(selector.slice(1));
  }
  if (selector.startsWith("[data-") && selector.endsWith("]")) {
    const body = selector.slice(6, -1);
    const equalAt = body.indexOf("=");
    const name = equalAt >= 0 ? body.slice(0, equalAt) : body;
    let expected = equalAt >= 0 ? body.slice(equalAt + 1) : null;
    if (expected && expected.startsWith('"') && expected.endsWith('"')) {
      expected = expected.slice(1, -1);
    }
    const key = name.replace(/-([a-z])/g, (_, char) => char.toUpperCase());
    if (!Object.prototype.hasOwnProperty.call(node.dataset || {}, key)) {
      return false;
    }
    return expected == null || String(node.dataset[key]) === expected;
  }
  return node.tagName === selector.toUpperCase();
}

const document = {
  documentElement: { clientHeight: 800, clientWidth: 1200, dataset: {} },
  body: createNode("body"),
  head: createNode("head"),
  scripts: [],
  createElement: createNode,
  getElementById(id) {
    return querySelectorFrom(this.body, `#\${id}`) || querySelectorFrom(this.head, `#\${id}`);
  },
  querySelector(selector) {
    return querySelectorFrom(this.body, selector) || querySelectorFrom(this.head, selector);
  },
  querySelectorAll(selector) {
    return [...querySelectorAllFrom(this.body, selector), ...querySelectorAllFrom(this.head, selector)];
  }
};

const window = {
  GenAppUi2App: { menus: [] },
  GenAppUi2ExposeTestHooks: true,
  __styleVars: {},
  __localStorage: {},
  __sessionStorage: {},
  __openCalls: [],
  CSS: { escape(value) { return String(value); } },
  crypto: {
    randomUUID() { return "uuid-for-test"; },
    subtle: {
      async digest(_algorithm, bytes) {
        const value = require("crypto").createHash("sha256").update(Buffer.from(bytes)).digest();
        return value.buffer.slice(value.byteOffset, value.byteOffset + value.byteLength);
      }
    }
  },
  CryptoJS: {
    lib: {
      WordArray: {
        create(words, sigBytes) {
          return { words, sigBytes };
        }
      }
    },
    enc: { Hex: "hex" },
    SHA256(wordArray) {
      const bytes = Buffer.alloc(wordArray.sigBytes);
      for (let index = 0; index < wordArray.sigBytes; index += 1) {
        bytes[index] = (wordArray.words[index >>> 2] >>> (24 - (index % 4) * 8)) & 0xff;
      }
      const value = require("crypto").createHash("sha256").update(bytes).digest("hex");
      return { toString(encoding) { assert.strictEqual(encoding, "hex"); return value; } };
    }
  },
  localStorage: {
    getItem(key) {
      return window.__localStorage[key] || "{}";
    },
    setItem(key, value) {
      window.__localStorage[key] = String(value);
    }
  },
  sessionStorage: {
    getItem(key) {
      return Object.prototype.hasOwnProperty.call(window.__sessionStorage, key) ? window.__sessionStorage[key] : null;
    },
    setItem(key, value) {
      window.__sessionStorage[key] = String(value);
    },
    removeItem(key) {
      delete window.__sessionStorage[key];
    }
  },
  location: { href: "https://example.test/sassie3/ui2/", pathname: "/sassie3/ui2/", search: "" },
  history: {
    replaceState(_state, _title, url) {
      const next = new URL(String(url));
      window.location.href = next.toString();
      window.location.pathname = next.pathname;
      window.location.search = next.search;
    }
  },
  open(url, target, features) {
    window.__openCalls.push({ url: String(url), target, features });
    return {};
  },
  name: "ui2-test",
  getComputedStyle() {
    return { getPropertyValue(name) { return window.__styleVars[name] || ""; } };
  },
  setTimeout() {},
  clearTimeout() {}
};
window.window = window;
window.document = document;
document.defaultView = window;

const context = {
  console,
  document,
  window,
  atob(value) {
    return Buffer.from(String(value), "base64").toString("binary");
  },
  btoa(value) {
    return Buffer.from(String(value), "binary").toString("base64");
  },
  URL,
  URLSearchParams,
  Event: class Event {
    constructor(type, options) {
      this.type = type;
      this.bubbles = !!options?.bubbles;
      this.cancelBubble = false;
      this.defaultPrevented = false;
    }
    stopPropagation() {
      this.cancelBubble = true;
    }
    preventDefault() {
      this.defaultPrevented = true;
    }
  },
  FormData: class FormData {
    constructor() {
      this.values = new Map();
    }
    set(key, value) {
      this.values.set(key, String(value));
    }
    append(key, value) {
      const current = this.values.get(key);
      if (current === undefined) {
        this.values.set(key, [String(value)]);
        return;
      }
      if (Array.isArray(current)) {
        current.push(String(value));
        return;
      }
      this.values.set(key, [current, String(value)]);
    }
    delete(key) {
      this.values.delete(key);
    }
    get(key) {
      return this.values.get(key);
    }
  },
  File: class File {
    constructor(parts, name, options) {
      this.parts = parts;
      this.name = name;
      this.type = options?.type || "";
    }
    toString() {
      return this.name;
    }
  },
  DataTransfer: class DataTransfer {
    constructor() {
      this.files = [];
      this.items = { add: (file) => { this.files.push(file); } };
    }
  },
  HTMLProgressElement: class HTMLProgressElement {},
  Option: class Option {
    constructor(text, value) {
      this.text = text;
      this.value = value;
    }
  }
};
context.globalThis = context;

const sessionStatus = createNode("button");
sessionStatus.id = "ui2-session-status";
const sessionProjectLabel = createNode("span");
sessionProjectLabel.id = "ui2-session-project-label";
sessionStatus.appendChild(sessionProjectLabel);
document.body.appendChild(sessionStatus);

vm.createContext(context);
vm.runInContext(surfaceSource, context, { filename: "plotly-surface.js" });
vm.runInContext(layoutSource, context, { filename: "plotly-layout.js" });
vm.runInContext(presentationSource, context, { filename: "plot-presentation.js" });
vm.runInContext(source, context, { filename: "ui2.js" });

const presentation = context.window.GenAppPlotPresentation;
assert.strictEqual(presentation.apiVersion, 1, "plot presentation helper exposes a versioned API");
const groupTrace = { type: "bar", meta: { series_role: "curve", series_group: "family_0123456789abcdeffedcba98" },
  marker: { pattern: { solidity: 0.4 } }, error_y: { array: [1] } };
const groupProfile = { palette: { red: "#f00", blue: "#00f" },
  styles: { curve: { line_width: 3 } },
  group_palettes: { repeated: { color: ["red", "blue"], marker_pattern: ["/", "x"] } } };
const groupStyled = presentation.styleTrace(
  groupTrace, { token: "curve", groupPalette: "repeated" }, groupProfile, {});
assert.notStrictEqual(groupStyled, groupTrace, "trace styling is copy-on-write");
assert.ok(["#f00", "#00f"].includes(groupStyled.marker.color), "group palette selects a color");
assert.ok(["/", "x"].includes(groupStyled.marker.pattern.shape), "marker pattern is nested correctly");
assert.strictEqual(groupStyled.marker.pattern.solidity, 0.4, "existing marker pattern fields survive");
assert.strictEqual(groupStyled.marker.symbol, undefined,
  "bar traces do not receive scatter-only marker symbols");
assert.strictEqual(groupTrace.line, undefined, "source trace is unchanged");
const lineStyled = presentation.styleTrace(
  { type: "scatter3d", meta: groupTrace.meta, error_z: { array: [1] } },
  { token: "curve", groupPalette: "repeated" }, groupProfile, {});
assert.strictEqual(lineStyled.line.width, 3, "line token style is applied to scatter traces");
assert.ok(lineStyled.error_z.color, "3-D uncertainty receives the resolved presentation color");
assert.strictEqual(lineStyled.marker?.pattern, undefined,
  "scatter traces do not receive Plotly bar-only marker patterns");
const plainTrace = { x: [1], y: [2] };
assert.strictEqual(presentation.styleTrace(plainTrace, null, groupProfile, {}), plainTrace,
  "metadata-free traces retain default Plotly rendering");
const inheritedSurfaceProfile = presentation.resolveProfile("child", {
  schema_version: 1,
  profiles: {
    base: {
      palette: { primary: "#112233", reference: "#445566" },
      palette_variants: {
        light_surface: { primary: "#223344", reference: "#556677" },
        dark_surface: { primary: "#ddeeff" }
      }
    },
    child: {
      inherits: "base",
      palette_variants: { light_surface: { primary: "#334455" } }
    }
  }
});
assert.strictEqual(inheritedSurfaceProfile.palette_variants.light_surface.primary, "#334455",
  "child surface variants override one inherited palette token");
assert.strictEqual(inheritedSurfaceProfile.palette_variants.light_surface.reference, "#556677",
  "surface variant inheritance retains omitted parent tokens");
assert.strictEqual(
  presentation.profileForSurface(inheritedSurfaceProfile, "#202725", "#f7f8f6").palette.primary,
  "#ddeeff", "a dark final plot surface selects the dark-surface palette overlay");
assert.strictEqual(
  presentation.profileForSurface(inheritedSurfaceProfile, "rgba(255, 255, 255, 0.8)", "#202725").palette.primary,
  "#334455", "surface selection composites an alpha plot color against its paper surface");
assert.strictEqual(
  presentation.profileForSurface(inheritedSurfaceProfile, "not-a-color", "#202725").palette.primary,
  "#112233", "an unclassifiable final plot surface falls back to the base palette");
assert.strictEqual(inheritedSurfaceProfile.palette.primary, "#112233",
  "surface palette selection never mutates the resolved profile");

const hooks = context.window.GenAppUi2TestHooks;
verifyFinalResponseTiming();
if (process.env.UI2_FINAL_RESPONSE_ONLY === "1") process.exit(0);

// Native fallback consumes the same opt-in group availability as React.
const availabilitySavedView = hooks.state.view;
const availabilityRoot = createNode("div");
document.body.appendChild(availabilityRoot);
hooks.setNativeOutputRootForTest(availabilityRoot);
hooks.state.view = {renderer:"react", results:{groups:[
  {outputs:["optional_a", "optional_b"], visibility:"available"},
  {outputs:["shared_output"], visibility:"available"},
  {outputs:["shared_output", "declared_output"]},
  {outputs:["dynamic_output"], visibility:"available"}
]}};
hooks.beginRuntimeOutputContext("neutral_availability", "signed");
const availabilityFields = ["optional_a", "optional_b", "shared_output", "declared_output", "unassigned_output"]
  .map(id => ({id, type:"text", role:"output"}));
availabilityFields.push({id:"dynamic_output", type:"text", role:"output", dynamicoutput:"true", idprefix:"child", max:"2"});
availabilityRoot.appendChild(hooks.renderSection("Outputs", availabilityFields, "output"));
const availabilityRow = id => availabilityRoot.querySelector('[data-field-id="' + id + '"]');
hooks.refresh_native_output_availability();
assert.strictEqual(availabilityRow("optional_a").hidden, true, "native fallback hides an absent optional static row even when view requests React");
assert.strictEqual(availabilityRow("optional_b").hidden, true);
for (const id of ["shared_output", "declared_output", "unassigned_output"]) {
  assert.notStrictEqual(availabilityRow(id).hidden, true, "default and unassigned rows retain placeholders");
}
const availabilitySignedToken = hooks.runtimeOutputToken();
const availabilityPayload = {optional_a:"signed output", dynamic_output:{items:[{value:"dynamic result"}]}};
const availabilityBefore = JSON.stringify(availabilityPayload);
hooks.applyRuntimePayload(availabilityPayload, availabilitySignedToken);
assert.strictEqual(availabilityRow("optional_a").hidden, false, "received output reveals its row");
assert.strictEqual(availabilityRow("optional_b").hidden, false, "any available member reveals the whole static group");
assert.strictEqual(availabilityRow("dynamic_output").hidden, false, "dynamic lifecycle still reveals populated rows");
hooks.applyRuntimePayload({dynamic_output:{items:[]}});
assert.strictEqual(availabilityRow("dynamic_output").hidden, true, "empty dynamic items still clear the row");
hooks.refresh_native_output_availability();
assert.strictEqual(availabilityRow("dynamic_output").hidden, true, "sticky availability cannot reopen an empty dynamic row");
hooks.applyRuntimePayload({dynamic_output:{items:[{value:"again"}]}});
assert.strictEqual(availabilityRow("dynamic_output").hidden, false, "dynamic rows repopulate normally");
hooks.applyRuntimePayload({_status:"complete", declared_output:"complete"});
assert.strictEqual(availabilityRow("optional_a").hidden, false, "omitted incremental keys do not erase availability");
assert.strictEqual(JSON.stringify(availabilityPayload), availabilityBefore, "availability never mutates source results");
hooks.beginRuntimeOutputContext("neutral_availability", "positive");
assert.strictEqual(availabilityRow("optional_a").hidden, true, "switching jobs clears prior optional availability");
hooks.applyRuntimePayload({optional_a:"late"}, availabilitySignedToken);
assert.strictEqual(availabilityRow("optional_a").hidden, true, "stale job output cannot reveal the optional row");
hooks.applyRuntimePayload({_status:"complete", declared_output:"positive-only final"});
assert.strictEqual(availabilityRow("optional_a").hidden, true, "completed and historical payloads may omit optional outputs");
availabilityRow("optional_a").classList.add("ui2-hidden");
hooks.applyRuntimePayload({optional_a:"visible group, hidden field repeat"});
assert(availabilityRow("optional_a").classList.contains("ui2-hidden"), "availability leaves field repeat visibility intact");
hooks.setReactWorkbenchRootForTest(createNode("div"));
hooks.beginRuntimeOutputContext("neutral_availability", "react");
assert.strictEqual(availabilityRow("optional_a").hidden, false, "active React owns its DOM visibility");
hooks.setReactWorkbenchRootForTest(null);
hooks.refresh_native_output_availability();
assert.strictEqual(availabilityRow("optional_a").hidden, true, "native mount consumes the current snapshot after React unmounts");
hooks.setNativeOutputRootForTest(null);
availabilityRoot.remove();
hooks.state.view = availabilitySavedView;
hooks.beginRuntimeOutputContext("");
// Allow this regression block to run independently of unrelated runtime checks.
if (process.env.UI2_NATIVE_AVAILABILITY_ONLY === "1") process.exit(0);

// #349 is explicitly opt-in; no default behavior or role-based selection.
const hoverSelectionApi = window.GenAppPlotlyLayout;
const hoverSelectionFigure = {data:[
  {type:'scatter',mode:'markers',x:[1],y:[2],name:'points'},
  {type:'scatter',mode:'lines',x:[1],y:[2],name:'line'}],layout:{hovermode:'closest'}};
const hoverSelectionOption = {hover_trace_selection:'lines-markers'};
const hoverSelectionSaved = JSON.stringify(hoverSelectionFigure);
assert.strictEqual(hoverSelectionApi.hover_trace_selection_buttons(hoverSelectionFigure,{}).length,0);
assert.strictEqual(hoverSelectionApi.hover_trace_selection_buttons(hoverSelectionFigure,{hover_trace_selection:'invalid'}).length,0);
assert.deepStrictEqual(Array.from(hoverSelectionApi.hover_trace_selection_buttons(hoverSelectionFigure,hoverSelectionOption),b=>b.title),
  ['Hover all traces','Hover lines','Hover markers']);
assert.strictEqual(hoverSelectionApi.hover_trace_selection_buttons({data:[hoverSelectionFigure.data[0]]},hoverSelectionOption).length,0);
assert.strictEqual(hoverSelectionApi.hover_trace_selection_buttons({data:[...hoverSelectionFigure.data,{type:'scatter3d',mode:'lines'}]},hoverSelectionOption).length,0);
assert.strictEqual(JSON.stringify(hoverSelectionFigure),hoverSelectionSaved,'button creation preserves original figure');
const hoverSelectionView = hooks.state.view;
const hoverSelectionHost = createNode('div');hoverSelectionHost.dataset.outputFieldId='neutral_hover';
hooks.state.view={results:{groups:[{outputs:['neutral_hover'],plotPresentation:hoverSelectionOption}]}};
assert.strictEqual(hooks.plotPresentationForOutput(hoverSelectionHost).hover_trace_selection,'lines-markers','native declared output resolves opt-in');
hooks.state.view.results.groups.push({outputs:['neutral_hover'],plotPresentation:{}});
assert.strictEqual(hooks.plotPresentationForOutput(hoverSelectionHost).hover_trace_selection,undefined,'conflicting native declarations fail closed');
hoverSelectionHost.dataset.plotPresentation=JSON.stringify(hoverSelectionOption);
assert.strictEqual(hooks.plotPresentationForOutput(hoverSelectionHost).hover_trace_selection,'lines-markers','explicit React host resolves opt-in');
hoverSelectionHost.dataset.plotPresentation='{}';
assert.strictEqual(hooks.plotPresentationForOutput(hoverSelectionHost).hover_trace_selection,undefined,'explicit host opt-out wins');
hooks.state.view=hoverSelectionView;
if (process.env.UI2_HOVER_SELECTION_ONLY === "1") process.exit(0);

const preferenceForm = createNode("form");
preferenceForm.dataset.settingsScope = "settings";
function addPreference(id, checked, disabled) {
  const input = createNode("input");
  input.dataset.fieldId = id;
  input.type = "checkbox";
  input.checked = checked;
  input.disabled = disabled;
  preferenceForm.appendChild(input);
}
addPreference("visible", false, false);
addPreference("next_job_environment", true, false);
addPreference("_setgroup_groups_staff", false, false);
addPreference("_setgroup_groups_hidden", true, true);
const preferences = hooks.buildUtilityFormData(preferenceForm, {});
assert.strictEqual(preferences.get("_settings_scope"), "settings");
assert.strictEqual(preferences.get("visible"), "off");
assert.strictEqual(preferences.get("next_job_environment"), "on");
assert.strictEqual(preferences.get("_setgroup_groups_staff"), "off");
assert.strictEqual(preferences.get("_setgroup_groups_hidden"), undefined);

assert.strictEqual(hooks.projectCreationFormData("example", "").get("_settings_scope"), "project");
if (process.env.UI2_SETTINGS_ONLY === "1") process.exit(0);

const numericSavedFigure = {data:[{type:"scatter",x:[0.04515],y:[0.01965],error_y:{array:[0.0008006]}}],layout:{yaxis:{type:"log"}}};
const numericSavedBefore = JSON.stringify(numericSavedFigure);
window.GenAppUi2App.directives = {ui2_plotly_hover_number_format:".5e"};
const numericDisplayFigure = hooks.plotlyDisplayFigure(numericSavedFigure);
numericDisplayFigure.data[0].yhoverformat = ".5e";
numericDisplayFigure.layout.yaxis.hoverformat = ".5e";
assert.strictEqual(JSON.stringify(numericSavedFigure),numericSavedBefore,"opted-in UI2 formatting uses detached display data");
const numericApplyCalls=[];
const numericOriginalApply=window.GenAppPlotlyLayout.applyNumericHoverFormat;
window.GenAppPlotlyLayout.applyNumericHoverFormat=(plot,format)=>numericApplyCalls.push([plot,format]);
const numericOutput=createNode("div");
hooks.applyPlotlyNumericHoverFormat(numericOutput);
assert.strictEqual(numericApplyCalls[0][0],numericOutput);
assert.strictEqual(numericApplyCalls[0][1],".5e","UI2 forwards the application format to the shared helper");
window.GenAppPlotlyLayout.applyNumericHoverFormat=numericOriginalApply;
window.GenAppUi2App.directives={};
const plainDisplayFigure = hooks.plotlyDisplayFigure(numericSavedFigure);
// Normalize the VM's objects before comparing the saved JSON content.
assert.deepStrictEqual(JSON.parse(JSON.stringify(plainDisplayFigure)), JSON.parse(numericSavedBefore),
  "without hover directives UI2 preserves the figure contents");
plainDisplayFigure.data[0].y[0] = 42;
plainDisplayFigure.data[0].error_y.array[0] = 0.5;
plainDisplayFigure.layout.yaxis.type = "linear";
assert.strictEqual(JSON.stringify(numericSavedFigure), numericSavedBefore,
  "display edits leave saved values, uncertainties and axis settings intact");

// Neutral tool fixtures exercise shared behavior without application ids.
assert(hooks.isToolView({layout:"tool"}));
assert(!hooks.isToolView({layout:"workbench"}));
const savedToolState = {module:hooks.state.module, view:hooks.state.view,
  moduleId:hooks.state.moduleId, session:hooks.state.session, toolJobs:hooks.state.toolJobs};
hooks.state.moduleId = "neutral_report_tool";
hooks.state.module = {submit_label:"Refresh report", noreset:"true", autosubmit:"true",fields:[]};
hooks.state.view = {layout:"tool",tool:{stopLabel:"Stop report"}};
hooks.state.session = {logon:"test_admin"};
hooks.state.toolJobs = {};
let toolActions = hooks.renderActionBar();
assert.strictEqual(toolActions.children[0].textContent,"Refresh report");
assert(!toolActions.children.some(n=>n.type === "reset"),"noreset removes the reset action");
assert(toolActions.children.find(n=>n.dataset.toolStop).disabled,"stop is disabled without an owned running tool");
hooks.state.toolJobs.neutral_report_tool={uuid:"owned-run",logon:"test_admin"};
assert.strictEqual(hooks.currentToolJob().uuid,"owned-run");
assert(!hooks.renderActionBar().children.find(n=>n.dataset.toolStop).disabled);
hooks.state.session.logon="another_admin";
assert.strictEqual(hooks.currentToolJob(),null,"tool ownership never crosses login sessions");
hooks.state.session.logon="test_admin";
hooks.state.toolJobs={};
const plainReport=hooks.renderSection("Report",[],"output",true);
assert(!plainReport.querySelector("h2"),"tool report has no canonical header");
assert.strictEqual(plainReport.querySelector(".ui2-section-body").children.length,0,
  "empty tool reports keep an output host without distracting help text");
assert(hooks.renderSection("Outputs",[],"output").querySelector("h2"),
  "ordinary modules retain their canonical header");
const toolTimer=window.setTimeout;
const scheduledToolSubmissions=[];
window.setTimeout=callback=>scheduledToolSubmissions.push(callback);
const neutralToolForm=createNode("form");
hooks.initializeToolView(neutralToolForm);
assert.strictEqual(scheduledToolSubmissions.length,1,"output-only opted-in tools load automatically");
hooks.initializeToolView(neutralToolForm,{preserveSwitch:true});
assert.strictEqual(scheduledToolSubmissions.length,1,"reattachment never submits another tool run");
hooks.state.module.fields=[{id:"repair",role:"input",type:"checkbox",default:false}];
hooks.initializeToolView(neutralToolForm);
assert.strictEqual(scheduledToolSubmissions.length,1,"a visible mutation checkbox prevents autosubmit");
hooks.state.view={}; hooks.state.module.fields=[];
hooks.initializeToolView(neutralToolForm);
assert.strictEqual(scheduledToolSubmissions.length,1,"ordinary modules do not opt into tool autosubmit");
window.setTimeout=toolTimer;
Object.assign(hooks.state,savedToolState);

const embeddedPage = hooks.renderSystemTool({
  moduleid: "protected_admin",
  label: "Account Administration",
  embedded_page: {
    url: "auth/access-control.php",
    title: "Access control"
  }
}, []);
const embeddedFrame = embeddedPage.querySelector("iframe");
assert(embeddedFrame, "an opted-in embedded page renders without the ordinary module form");
assert.strictEqual(
  embeddedFrame.src,
  "https://example.test/sassie3/ui2/auth/access-control.php",
  "an embedded page resolves relative to the current UI2 deployment path"
);
assert.strictEqual(embeddedFrame.title, "Access control", "an embedded page has an accessible title");
assert.strictEqual(
  embeddedFrame.getAttribute("sandbox"),
  "allow-forms allow-same-origin",
  "an embedded page is limited to its same-origin form workflow"
);
assert.strictEqual(
  hooks.renderSystemTool({ moduleid: "ordinary_module", label: "Ordinary module" }, []),
  null,
  "a module without embedded_page retains the ordinary renderer"
);
const rejectedEmbeddedPage = hooks.renderSystemTool({
  moduleid: "unsafe_admin",
  embedded_page: { url: "https://outside.example/access-control.php" }
}, []);
assert.strictEqual(
  rejectedEmbeddedPage.querySelector("iframe"),
  null,
  "a cross-origin embedded page fails closed"
);
assert.match(
  rejectedEmbeddedPage.querySelector(".ui2-error").textContent,
  /valid same-origin URL/,
  "an invalid embedded-page declaration reports a configuration error"
);

const utilityStatusFields = [
  { role: "input", id: "preference", label: "Preference", type: "text" },
  { role: "output", id: "status", label: "Status", type: "textarea" }
];
const settingsTool = hooks.renderUserConfigTool(
  { moduleid: "sys_user_config" },
  utilityStatusFields
);
assert.strictEqual(
  settingsTool.querySelectorAll(".ui2-submit-status").length,
  1,
  "UI2 Settings presents one inline status surface"
);
assert.strictEqual(
  settingsTool.querySelector(".ui2-submit-status").getAttribute("role"),
  "status",
  "UI2 Settings keeps its inline status as an accessible live region"
);
assert.strictEqual(
  settingsTool.querySelectorAll("[data-output-field-id]").length,
  0,
  "UI2 Settings does not repeat the response in a declared output panel"
);
const registerTool = hooks.renderRegisterTool(
  { moduleid: "sys_register", submit_label: "Register" },
  utilityStatusFields
);
assert.strictEqual(
  registerTool.querySelectorAll("[data-output-field-id]").length,
  1,
  "other utility tools retain their declared output panels"
);

const moduleAuditRoot = process.env.UI2_MODULE_AUDIT_ROOT || "";
if (moduleAuditRoot) {
  const readCommentedJson = (filePath) => JSON.parse(
    fs.readFileSync(filePath, "utf8").replace(/^\\s*#.*\$/gm, "")
  );
  const menu = readCommentedJson(path.join(moduleAuditRoot, "menu.json"));
  const activeModuleIds = Array.from(new Set(
    (menu.menu || []).flatMap((group) => (group.modules || []).map((module) => module.id))
  ));
  const results = [];
  activeModuleIds.forEach((moduleId) => {
    const modulePath = path.join(moduleAuditRoot, "modules", moduleId + ".json");
    if (!fs.existsSync(modulePath)) {
      return;
    }
    const moduleDefinition = readCommentedJson(modulePath);
    hooks.state.module = moduleDefinition;
    const inputFields = (moduleDefinition.fields || []).filter((field) => field.role !== "output");
    const byId = new Map(inputFields.map((field) => [field.id, field]));
    inputFields.filter((field) => field.type === "lrfile" && field.repeat).forEach((field) => {
      const expression = String(field.repeat);
      const conditional = /(^|[^A-Za-z0-9_:])!|&&|\\|\\||[()]/.test(expression);
      const controller = conditional ? null : byId.get(expression.split(":")[0].trim());
      const expectedRows = Boolean(
        controller
          && ["true", "yes"].includes(String(controller.repeater || "").toLowerCase())
          && (
            String(controller.tableize || "").toLowerCase() === "true"
              || ["integer", "integerpair"].includes(String(controller.type || "").toLowerCase())
          )
      );
      const actualRows = hooks.fileFieldUsesRepeatTableRows(field);
      assert.strictEqual(
        actualRows,
        expectedRows,
        moduleId + ":" + field.id + " has the correct scalar-versus-table restore classification"
      );
      results.push({ moduleId, fieldId: field.id, rows: actualRows });
    });
  });
  const scalarResults = results.filter((result) => !result.rows);
  const rowResults = results.filter((result) => result.rows);
  assert.strictEqual(scalarResults.length, 44, "current SASSIE-web app has 44 scalar conditional server-file fields");
  assert.strictEqual(rowResults.length, 11, "current SASSIE-web app has 11 repeated-row server-file controls");
  console.log("MODULE_AUDIT scalar=" + scalarResults.length + " repeated=" + rowResults.length);
  Array.from(new Set(results.map((result) => result.moduleId))).forEach((moduleId) => {
    const scalar = scalarResults.filter((result) => result.moduleId === moduleId).map((result) => result.fieldId);
    const repeated = rowResults.filter((result) => result.moduleId === moduleId).map((result) => result.fieldId);
    console.log(
      "MODULE_AUDIT " + moduleId
        + " scalar=[" + scalar.join(",") + "]"
        + " repeated=[" + repeated.join(",") + "]"
    );
  });
}
assert(hooks, "test hooks were exposed");
assert.strictEqual(hooks.buildReleaseDetails(), null, "applications without a manifest opt-in have no version details panel");

const releaseComponents = hooks.normalizeReleaseManifest({
  schema_version: 1,
  components: [
    {
      component_id: "fixture_app",
      version: "1.2.3-beta.1",
      display_version: "Fixture App 1.2.3 Beta 1",
      release_stage: "beta",
      release_date: null,
      source_revision: "0123456789abcdef0123456789abcdef01234567",
      tag_name: null,
      release_url: null
    }
  ]
});
assert.strictEqual(releaseComponents.length, 1, "release manifest schema 1 is accepted");
assert.strictEqual(releaseComponents[0].componentId, "fixture_app", "release component identity is retained");
assert.strictEqual(hooks.releaseStatusText(releaseComponents[0]), "Unreleased", "missing publication date is labelled unreleased");
assert.strictEqual(
  hooks.releaseStatusText({ releaseDate: "2026-09-13" }),
  "Released 2026-09-13",
  "published release status uses the declared UTC date"
);
assert.strictEqual(
  hooks.normalizeReleaseManifest({ schema_version: 2, components: [] }),
  null,
  "unknown release manifest schema is rejected"
);
assert.strictEqual(
  hooks.normalizeReleaseManifest({
    schema_version: 1,
    components: [
      { component_id: "duplicate", version: "1", display_version: "One", release_stage: "final" },
      { component_id: "duplicate", version: "2", display_version: "Two", release_stage: "final" }
    ]
  }),
  null,
  "duplicate release component identities are rejected"
);


const oldBuild = "a".repeat(40);
const currentBuild = "b".repeat(40);
window.GenAppUi2App.sourceRevisionMetadata = {schema_version:1,components:[{component_id:"fixture_app",revision:oldBuild}]};
const installedPayload = {
  schema_version: 1, installed_tracking: 1,
  components: [{component_id:"fixture_app",version:"1.0",display_version:"Fixture 1.0",release_stage:"beta",
    source_revision:oldBuild,installed:{version:"1.1",status:"recorded",revision:currentBuild}}]
};
const installed = hooks.normalizeReleaseManifest(installedPayload)[0];
assert.strictEqual(installed.installedRevision,currentBuild,"fetched installed revision wins over stale embedded source metadata");
assert.strictEqual(installed.sourceRevision,oldBuild,"release identity remains separate from installed identity");
assert.strictEqual(installed.installedVersion,"1.1","actual installed package version may differ from release template");
const legacyPayload = JSON.parse(JSON.stringify(installedPayload));
delete legacyPayload.installed_tracking;
assert.strictEqual(hooks.normalizeReleaseManifest(legacyPayload)[0].sourceRevision,oldBuild,"non-opted applications retain embedded revision behavior");
installedPayload.components[0].installed=null;
assert.strictEqual(hooks.normalizeReleaseManifest(installedPayload)[0].installedStatus,"not_recorded","unrecorded installation never falls back to checkout HEAD");
for (const status of ["modified","mixed","not_recorded"]) {
  installedPayload.components[0].installed={version:"1.0",status,revision:status==="modified"?currentBuild:null};
  assert.strictEqual(hooks.normalizeReleaseManifest(installedPayload)[0].installedStatus,status);
}
installedPayload.components[0].installed={version:"1.0",status:"recorded",revision:null};
assert.strictEqual(hooks.normalizeReleaseManifest(installedPayload),null,"recorded builds require a valid revision");
delete window.GenAppUi2App.sourceRevisionMetadata;

async function verifyInstalledVersionRefresh() {
  const savedDirectives=window.GenAppUi2App.directives;
  const savedFetch=context.fetch;
  window.GenAppUi2App.directives={ui2_release_manifest_url:"release-manifest.json"};
  let count=0;
  installedPayload.components[0].installed={version:"1.0",status:"recorded",revision:oldBuild};
  context.fetch=async (_url,options)=>{
    assert.strictEqual(options.cache,"no-store");
    count+=1;
    return {ok:true,json:async()=>JSON.parse(JSON.stringify(installedPayload))};
  };
  const details=hooks.buildReleaseDetails();
  await hooks.renderReleaseManifest(details);
  assert.strictEqual(details.querySelector(".ui2-release-revision").textContent,oldBuild.slice(0,12));
  installedPayload.components[0].installed.revision=currentBuild;
  details.open=true;
  details.dispatchEvent(new context.Event("toggle"));
  await new Promise(setImmediate);
  assert.strictEqual(count,2,"reopening version details fetches a fresh stack");
  assert.strictEqual(details.querySelectorAll(".ui2-release-list").length,1,"refresh replaces the previous list");
  assert.strictEqual(details.querySelector(".ui2-release-revision").textContent,currentBuild.slice(0,12));
  context.fetch=async()=>{throw new Error("offline");};
  await hooks.renderReleaseManifest(details);
  assert.strictEqual(details.querySelectorAll(".ui2-release-list").length,0,"failed refresh never presents stale records as current");
  assert(details.querySelector(".ui2-release-loading").textContent.includes("unavailable"));
  context.fetch=savedFetch;
  window.GenAppUi2App.directives=savedDirectives;
}

const coupledFields = [
  { id: "sample_source", type: "listbox", default: "prepared", repeat: "sample_count", required: true },
  { id: "sample_handling", type: "listbox", default: "keep", repeat: "sample_count", required: true }
];
const coupledPresentation = {
  layout: "repeated-cards",
  fieldPresentations: {
    sample_source: {
      control: "repeated-coupled-choice-cards",
      choices: {
        prepared: { title: "Prepared data", values: { sample_source: "prepared", sample_handling: "keep" } },
        raw: { title: "Raw data", values: { sample_source: "raw", sample_handling: "reprocess" } }
      }
    },
    sample_handling: { control: "repeated-coupled-value", owner: "sample_source" }
  }
};
const coupledForm = createNode("form");
coupledForm.id = "ui2-form";
coupledForm.appendChild(hooks.renderTableizedRepeater({
  controller: { id: "sample_count", type: "integer", default: 2, repeater: true, tableize: true },
  fields: coupledFields
}, "input", coupledPresentation));
document.body.appendChild(coupledForm);
const coupledInputTargets = [];
coupledForm.addEventListener("input", (event) => {
  coupledInputTargets.push(event.target);
  hooks.syncValues(coupledForm);
});
coupledForm.addEventListener("change", () => hooks.syncValues(coupledForm));
const firstCoupledGroup = coupledForm.querySelector(".ui2-repeated-coupled-choice-cards");
const firstCoupledRadios = firstCoupledGroup.querySelectorAll('input[type="radio"]');
assert.strictEqual(
  firstCoupledGroup.querySelectorAll("label").every((card) => !card.htmlFor),
  true,
  "nested coupled radio cards do not also target the same input through a for attribute"
);
const firstSource = coupledForm.querySelectorAll('[data-field-id="sample_source"]')
  .find((control) => control.dataset.repeatTableIndex === "0");
const firstHandling = coupledForm.querySelectorAll('[data-field-id="sample_handling"]')
  .find((control) => control.dataset.repeatTableIndex === "0");
assert.strictEqual(firstSource.value, "prepared", "coupled repeated owner starts from its declared row default");
assert.strictEqual(firstHandling.value, "keep", "coupled repeated companion starts from its declared row default");
firstSource.value = "";
firstHandling.value = "";
hooks.syncValues(coupledForm);
assert.strictEqual(firstSource.value, "prepared", "an entirely blank coupled row is restored from its declared guided default");
assert.strictEqual(firstHandling.value, "keep", "blank coupled companion state is restored with the same guided default");
firstCoupledRadios[0].checked = false;
firstCoupledRadios[1].checked = true;
firstCoupledRadios[1].dispatchEvent(new context.Event("input", { bubbles: true }));
firstCoupledRadios[1].dispatchEvent(new context.Event("change", { bubbles: true }));
assert.strictEqual(firstSource.value, "raw", "a coupled radio input updates the submitted owner value before form synchronization");
assert.strictEqual(firstHandling.value, "reprocess", "a coupled radio input updates its submitted companion before form synchronization");
assert.strictEqual(firstCoupledRadios[1].checked, true, "the newly selected coupled radio remains selected after synchronization");
assert.strictEqual(coupledInputTargets.includes(firstCoupledRadios[1]), false, "visual coupled-radio input does not reach the form synchronizer");
assert.strictEqual(coupledInputTargets.includes(firstSource), true, "coupled selection publishes its update through the canonical owner control");
coupledForm.remove();

const surface = context.window.GenAppPlotlySurface;
assert(surface, "shared Plotly surface policy was exposed");
assert.strictEqual(surface.isDark("rgb(32 39 37)"), true, "surface policy recognizes a dark CSS rgb surface");
assert.strictEqual(surface.isDark("rgba(255, 255, 255, 0.8)", "#202725"), false, "surface policy composites alpha before evaluating luminance");
assert.strictEqual(surface.tokensFor("#202725").text, "#eef4f1", "dark surfaces receive light neutral text");
assert.strictEqual(surface.tokensFor("#f7f8f6").text, "#17201d", "light surfaces receive dark neutral text");

const imageOutput = hooks.renderImageOutputShell({ id: "density_slice_xy", type: "image", label: "density XY center slice" }, "image");
hooks.renderImageOutput(imageOutput, "results/run_0/density_slice_xy.png");
const imageNode = imageOutput.querySelector(".ui2-output-image-content");
assert.strictEqual(imageNode.src, "/sassie3/results/run_0/density_slice_xy.png", "UI2 image output assigns a returned PNG path to an img element at the application root");
assert.strictEqual(imageNode.hidden, false, "UI2 image output reveals the image when a path is available");
assert.strictEqual(imageOutput.querySelector(".ui2-output-image-placeholder").hidden, true, "UI2 image output hides its placeholder after a path arrives");
hooks.renderImageOutput(imageOutput, "");
assert.strictEqual(imageNode.hidden, true, "UI2 image output returns to an empty state when the path is cleared");

window.GenAppUi2App.menus = [{
  id: "simulate",
  modules: [{ id: "monomer_monte_carlo" }]
}];
const parsedSwitch = hooks.switchTargetFromValue("simulate/monomer_monte_carlo/no_project_specified/uuid-123");
assert.strictEqual(parsedSwitch.menuId, "simulate", "UI2 retains the legacy reattach menu id");
assert.strictEqual(parsedSwitch.moduleId, "monomer_monte_carlo", "UI2 retains the legacy reattach module id");
assert.strictEqual(parsedSwitch.project, "no_project_specified", "UI2 retains the legacy reattach project");
assert.strictEqual(parsedSwitch.uuid, "uuid-123", "UI2 retains the legacy reattach uuid");
assert.throws(
  () => hooks.switchTargetFromValue("monomer_monte_carlo/no_project_specified/uuid-123"),
  /Invalid legacy reattach target/,
  "UI2 rejects noncanonical reattach target shapes instead of guessing the module"
);
assert.throws(
  () => hooks.switchTargetFromValue("simulate/not_generated/no_project_specified/uuid-123"),
  /not a generated UI2 module/,
  "UI2 rejects a switch target outside the generated menu/module map"
);
window.location.href = "https://example.test/sassie3/ui2/?_switch=simulate%2Fmonomer_monte_carlo%2Fno_project_specified%2Fuuid-123&ui2theme=dark#results";
window.location.pathname = "/sassie3/ui2/";
window.location.search = "?_switch=simulate%2Fmonomer_monte_carlo%2Fno_project_specified%2Fuuid-123&ui2theme=dark";
hooks.syncModuleRoute("monomer_monte_carlo", { preserveSwitch: true });
assert.strictEqual(
  window.location.search,
  "?_switch=simulate%2Fmonomer_monte_carlo%2Fno_project_specified%2Fuuid-123&ui2theme=dark",
  "UI2 keeps the reattach command while its attached module is loading"
);
hooks.syncModuleRoute("build_utilities");
assert.strictEqual(
  window.location.search,
  "?ui2theme=dark&module=build_utilities",
  "ordinary module navigation replaces a stale reattach command with the selected module"
);
assert.strictEqual(
  new URL(window.location.href).hash,
  "#results",
  "route cleanup preserves the URL fragment"
);
hooks.syncMenuRoute("build");
assert.strictEqual(window.location.search, "?ui2theme=dark&menu=build", "menu navigation records the visible menu group");
hooks.syncReattachRoute("simulate/monomer_monte_carlo/no_project_specified/uuid-123");
assert.strictEqual(
  window.location.search,
  "?ui2theme=dark&_switch=simulate%2Fmonomer_monte_carlo%2Fno_project_specified%2Fuuid-123",
  "same-window reattachment replaces ordinary navigation with the attached job route"
);
const sidebarModuleSelection = createNode("nav");
const previousSidebarModule = createNode("button");
previousSidebarModule.className = "ui2-module-button";
previousSidebarModule.dataset.moduleId = "alpha";
previousSidebarModule.setAttribute("aria-current", "page");
const selectedSidebarModule = createNode("button");
selectedSidebarModule.className = "ui2-module-button";
selectedSidebarModule.dataset.moduleId = "beta";
sidebarModuleSelection.appendChild(previousSidebarModule);
sidebarModuleSelection.appendChild(selectedSidebarModule);
hooks.syncSidebarModuleSelection(sidebarModuleSelection, "beta");
assert.strictEqual(
  previousSidebarModule.getAttribute("aria-current"),
  null,
  "sidebar navigation clears the previous module's selected marker after a module switch"
);
assert.strictEqual(
  selectedSidebarModule.getAttribute("aria-current"),
  "page",
  "sidebar navigation marks the newly selected module during the same refresh"
);
hooks.state.moduleId = "monomer_monte_carlo";
hooks.clearReattachRouteForProjectChange();
assert.strictEqual(
  window.location.search,
  "?ui2theme=dark&module=monomer_monte_carlo",
  "an explicit project change replaces the reattach command before reload can restore its old project"
);
const ready = hooks.beginViewReady();
assert.strictEqual(ready.resolved, false, "UI2 core waits until an asynchronous renderer reports mounted hosts");
hooks.markViewReady(ready.generation);
assert.strictEqual(ready.resolved, true, "UI2 core releases reattach only after renderer readiness");

assert.strictEqual(hooks.normalizeUi2Theme("dark"), "dark", "UI2 accepts the native dark theme id");
assert.strictEqual(hooks.normalizeUi2Theme("LIGHT"), "light", "UI2 normalizes native theme ids");
assert.strictEqual(hooks.normalizeUi2Theme("slate"), "slate", "UI2 accepts the legacy-default Slate theme id");
assert.strictEqual(hooks.normalizeUi2Theme("superhero"), "superhero", "UI2 accepts legacy-inspired theme ids");
assert.strictEqual(hooks.normalizeUi2Theme("unknown"), "slate", "UI2 falls back to Slate for unknown theme ids");
assert.strictEqual(hooks.currentUi2Theme(), "slate", "UI2 starts in Slate theme mode by default");
hooks.applyUi2Theme("cyborg");
assert.strictEqual(document.documentElement.dataset.ui2Theme, "cyborg", "UI2 applies named native themes at the document root");
hooks.setUi2ThemePreference("flatly", true);
assert.strictEqual(hooks.currentUi2Theme(), "flatly", "UI2 stores the active native theme");
assert.strictEqual(
  JSON.parse(window.__localStorage["genapp-ui2-preferences"]).ui2Theme,
  "flatly",
  "UI2 persists the native theme in UI2 preferences"
);
window.GenAppUi2App.directives = window.GenAppUi2App.directives || {};
window.GenAppUi2App.directives.ui2_plot_background_preference = "true";
assert.strictEqual(hooks.currentPlotBackgroundMode(), "match_panel", "UI2 defaults plot backgrounds to the application panel");
hooks.setPlotBackgroundModePreference("contrast_canvas", true);
assert.strictEqual(hooks.currentPlotBackgroundMode(), "contrast_canvas", "UI2 stores the contrasting canvas preference");
assert.strictEqual(JSON.parse(window.__localStorage["genapp-ui2-preferences"]).plotBackgroundMode, "contrast_canvas", "UI2 persists the plot background preference");
hooks.setPlotBackgroundModePreference("match_panel", true);
assert.strictEqual(
  hooks.ui2ThemeOptionValues().includes("Superhero~superhero") && hooks.ui2ThemeOptionValues().includes("Flatly~flatly"),
  true,
  "UI2 Settings exposes legacy-inspired theme candidates"
);
const nativeThemeFields = hooks.ui2UserConfigFields([
  { id: "project", type: "listbox" },
  { id: "newproject", type: "checkbox" },
  { id: "newprojectname", type: "text" },
  { id: "newprojectdesc", type: "textarea" },
  { id: "projectshare", type: "checkbox" },
  { id: "projectshareproject", type: "listbox" },
  { id: "projectsharewith", type: "listbox" },
  { id: "changetheme", type: "checkbox" },
  { id: "themetype", type: "listbox" },
  { id: "themedark", type: "listbox" },
  { id: "themelight", type: "listbox" },
  { id: "theme", type: "listbox" },
  { id: "help", type: "checkbox" }
]);
assert.strictEqual(
  nativeThemeFields.map((field) => field.id).join(","),
  "projectshare,projectshareproject,projectsharewith,ui2theme,help,ui2plotbackground,ui2hoverhelp",
  "UI2 moves project selection and creation out of Settings while retaining sharing and local preferences"
);
assert.strictEqual(
  nativeThemeFields.find((field) => field.id === "ui2theme").ui2LocalPreference,
  true,
  "UI2 marks the native theme Settings field as a local preference"
);
assert.strictEqual(
  JSON.stringify(hooks.normalizeProjectNames(["beta", "no_project_specified", "alpha", "beta"])),
  JSON.stringify(["alpha", "beta", "no_project_specified"]),
  "UI2 normalizes named projects and keeps the legacy fallback last"
);
assert.strictEqual(JSON.stringify(hooks.namedProjectNames([])), "[]", "UI2 recognizes a new user with no named projects");
assert.strictEqual(hooks.projectDisplayName("no_project_specified"), "No project", "UI2 hides the legacy fallback name");
assert.strictEqual(hooks.projectDisplayName("analysis_1"), "analysis_1", "UI2 preserves named-project labels");

hooks.state.session = { logon: "Joseph", project: "no_project_specified" };
const projectCreationData = hooks.projectCreationFormData("  first_project  ", "Initial work");
assert.strictEqual(projectCreationData.get("_settings_scope"), "project", "project creation is a partial settings update");
assert.strictEqual(projectCreationData.get("newproject"), "on", "project creation enables the legacy new-project action");
assert.strictEqual(projectCreationData.get("newproject-newprojectname"), "first_project", "project creation trims and submits the legacy repeated name");
assert.strictEqual(projectCreationData.get("newproject-newprojectdesc"), "Initial work", "project creation submits the optional description");
assert.strictEqual(projectCreationData.get("_logon"), "Joseph", "project creation retains the authenticated user context");
assert.strictEqual(projectCreationData.get("_project"), "no_project_specified", "project creation retains the current project context");

hooks.state.session = { logon: "Joseph", project: "" };
hooks.renderSessionState();
assert.strictEqual(sessionProjectLabel.textContent, "No project", "UI2 header gives the fallback project a user-facing name");
hooks.state.session.project = "no_project_specified";
hooks.renderSessionState();
assert.strictEqual(sessionProjectLabel.textContent, "No project", "UI2 header does not expose the legacy default project name");
hooks.state.session.project = "hello";
hooks.renderSessionState();
assert.strictEqual(sessionProjectLabel.textContent, "Project: hello", "UI2 header displays selected project names without replacing its selector cue");
hooks.state.session.project = "  ";
assert.strictEqual(hooks.sessionProjectName(), "no_project_specified", "UI2 treats blank project strings as the legacy default project");

const folderEntry = { id: btoa("./project"), text: "project", children: true };
const fileEntry = { id: btoa("./project/input.pdb"), text: "input.pdb | 1.2Mb | 2026 Jul 03 12:00:00 UTC" };
assert.strictEqual(hooks.serverFileEntryIsFolder(folderEntry), true, "UI2 recognizes server folder entries");
assert.strictEqual(hooks.serverFileEntryIsFolder(fileEntry), false, "UI2 recognizes server file entries");
assert.strictEqual(hooks.serverFileTreeSelectable(folderEntry, "lrfile"), false, "UI2 lrfile chooser does not select folders");
assert.strictEqual(hooks.serverFileTreeSelectable(fileEntry, "lrfile"), true, "UI2 lrfile chooser selects file leaves");
assert.strictEqual(hooks.serverFileTreeSelectable(folderEntry, "rpath"), true, "UI2 rpath chooser selects folders");
assert.strictEqual(hooks.serverFileTreeSelectable(fileEntry, "rpath"), false, "UI2 rpath chooser does not select file leaves");
assert.strictEqual(hooks.fileEntryName(fileEntry), "input.pdb", "UI2 server file tree strips metadata from the visible file name");
assert.strictEqual(hooks.fileEntryDetails(fileEntry), "1.2Mb | 2026 Jul 03 12:00:00 UTC", "UI2 server file tree preserves file metadata separately");
hooks.state.session = { logon: "Joseph", project: "hello" };
hooks.state.lastServerFileDir = "";
hooks.state.lastServerFileSessionKey = "";
assert.strictEqual(hooks.serverFileProjectDir(), btoa("./hello"), "UI2 server chooser can root at the current project without using project-scoped ajax");
assert.strictEqual(hooks.serverFileInitialDir(), btoa("./hello"), "UI2 server chooser starts in the current project when no path is remembered");
hooks.state.lastServerFileDir = btoa("./test3");
hooks.state.lastServerFileSessionKey = "Joseph:hello";
assert.strictEqual(hooks.serverFileInitialDir(), btoa("./test3"), "UI2 server chooser reopens the last folder in the same user/project session");
hooks.state.lastServerFileSessionKey = "Joseph:other";
assert.strictEqual(hooks.serverFileInitialDir(), btoa("./hello"), "UI2 server chooser ignores a remembered folder from another project session");
assert.strictEqual(hooks.serverFileParentDir(btoa("./hello/subdir")), btoa("./hello"), "UI2 server chooser computes an up-folder target");
assert.strictEqual(hooks.serverFileParentDir(btoa("./hello")), "#", "UI2 server chooser can move up from a project to the user root");
assert.strictEqual(hooks.serverFileRememberDirForSelection(fileEntry, "lrfile"), btoa("./project"), "UI2 remembers the containing folder after selecting a server file");
assert.strictEqual(hooks.serverFileRememberDirForSelection(folderEntry, "rpath"), btoa("./project"), "UI2 remembers the selected folder after selecting a server path");
assert.strictEqual(hooks.serverFileDirLabel(btoa("./project/subdir")), "User files / project/subdir", "UI2 labels server chooser paths relative to the user file root");

const fileManagerTable = createNode("table");
const fileManagerBody = createNode("tbody");
fileManagerTable.appendChild(fileManagerBody);
function addFileManagerSelection(id, parentId, checked) {
  const row = createNode("tr");
  row.dataset.fileId = id;
  row.dataset.parentId = parentId;
  const select = createNode("input");
  select.dataset.fileSelect = "1";
  select.checked = checked;
  row.appendChild(select);
  fileManagerBody.appendChild(row);
}
const selectedRootFile = btoa("./project/input.pdb");
const selectedNestedFile = btoa("./project/subdir/result.dat");
const nestedParent = btoa("./project/subdir");
addFileManagerSelection(selectedRootFile, "#", true);
addFileManagerSelection(selectedNestedFile, nestedParent, true);
addFileManagerSelection(btoa("./project/other.dat"), "#", false);
assert.strictEqual(
  hooks.fileManagerSelectedIds(fileManagerTable).join(","),
  [selectedRootFile, selectedNestedFile].join(","),
  "UI2 File Manager collects only checked encoded file ids"
);
assert.strictEqual(
  hooks.fileManagerSelectedParentIds(fileManagerTable).join(","),
  ["#", nestedParent].join(","),
  "UI2 File Manager refreshes each selected parent once"
);
const fileManagerRemovalPrompt = hooks.fileManagerRemovalPrompt([selectedRootFile, selectedNestedFile]);
assert(
  fileManagerRemovalPrompt.includes("project/input.pdb") && fileManagerRemovalPrompt.includes("project/subdir/result.dat"),
  "UI2 File Manager confirms the decoded selected paths before removal"
);
const topLevelProjectDirectory = {
  dataset: { fileId: btoa("./project"), depth: "0" },
  _ui2FileEntry: { children: true }
};
const nestedDirectory = {
  dataset: { fileId: btoa("./project/run_0"), depth: "1" },
  _ui2FileEntry: { children: true }
};
assert(
  hooks.fileManagerRemovalPrompt([topLevelProjectDirectory]).includes("can prevent affected runs from being reattached"),
  "UI2 File Manager warns before removing a top-level directory"
);
assert(
  hooks.fileManagerRemovalPrompt([nestedDirectory]).includes("can prevent affected runs from being reattached"),
  "UI2 File Manager warns before removing a nested directory"
);
assert.deepStrictEqual(
  hooks.fileManagerSelectedProjectRoots([topLevelProjectDirectory, nestedDirectory], ["project"]),
  ["project"],
  "UI2 File Manager identifies only a registered exact top-level directory as a project deletion"
);
assert.deepStrictEqual(
  hooks.fileManagerSelectedProjectRoots([topLevelProjectDirectory], []),
  [],
  "UI2 File Manager leaves an unregistered top-level directory as an ordinary file operation"
);
assert(
  hooks.fileManagerRemovalPrompt([topLevelProjectDirectory], ["project"]).includes("removes it from Settings"),
  "UI2 File Manager explains that deleting a registered root removes its active project identity"
);
const fileManagerDeleteFormData = hooks.fileManagerDeleteFormData([selectedRootFile, selectedNestedFile]);
assert.strictEqual(fileManagerDeleteFormData.get("_window"), "ui2-test", "UI2 File Manager delete retains the legacy window id");
assert.strictEqual(fileManagerDeleteFormData.get("_spec"), "fc_cache", "UI2 File Manager delete uses the legacy file-cache contract");
assert.strictEqual(fileManagerDeleteFormData.get("_delete"), selectedRootFile + "," + selectedNestedFile, "UI2 File Manager delete sends only the selected encoded ids");
assert.strictEqual(
  hooks.legacyInlineStatusText("The following projects are locked:<p>project_one<p>Therefore, no files were deleted<br>Please try again"),
  "The following projects are locked: project_one Therefore, no files were deleted Please try again",
  "UI2 File Manager renders legacy paragraph markup as readable inline status text"
);

["file", "lrfile", "rfile", "rpath"].forEach((type) => {
  const control = hooks.renderFileControl({ id: `\${type}_input`, type });
  const display = control.querySelector(".ui2-file-picker input");
  assert.strictEqual(display.type, "text", `UI2 \${type} control keeps a readable selection display`);
  assert.strictEqual(display.readOnly, true, `UI2 \${type} control does not accept an unrecoverable typed file value`);
  assert.strictEqual(display.autocomplete, "off", `UI2 \${type} control suppresses browser history suggestions`);
  assert.strictEqual(display.spellcheck, false, `UI2 \${type} control does not spellcheck file names or paths`);
});
const requiredLrfile = hooks.renderFileControl({ id: "pdbfile", type: "lrfile", required: "true" });
const requiredLrfileDisplay = requiredLrfile.querySelector(".ui2-file-picker input");
assert.strictEqual(requiredLrfileDisplay.required, true, "UI2 marks required top-level lrfile controls for shared submit validation");
const requiredFileForm = createNode("form");
requiredFileForm.appendChild(requiredLrfile);
const missingRequiredFile = hooks.validateModuleForm(requiredFileForm);
assert.strictEqual(
  missingRequiredFile.control,
  requiredLrfileDisplay,
  "UI2 shared validation rejects an empty required top-level lrfile before submit"
);
assert.match(
  missingRequiredFile.message,
  /pdbfile.*Please select a file/,
  "UI2 shared validation reports the missing required file field"
);
{
  const fields = [
    { id: "count", type: "integer", role: "input", hidden: "true", repeater: "true", default: 3 },
    { id: "attachment", type: "lrfile", role: "input", repeat: "count", required: "true", label: "Attachment" }
  ];
  const form = createNode("form");
  form.appendChild(hooks.renderSection("Inputs", fields, "input"));
  const inputs = form.querySelectorAll(".ui2-file-picker input");
  assert.strictEqual(inputs.length, 3);
  inputs.forEach((input, index) => { input.value = "sample-" + index + ".txt"; });
  for (const [index, input] of inputs.entries()) {
    const selected = input.value;
    input.value = "";
    const warning = hooks.validateModuleForm(form);
    assert.strictEqual(warning.control, input);
    assert.strictEqual(warning.message, "Attachment [" + (index + 1) + "]: Please select a file.");
    input.value = selected;
  }
  assert.strictEqual(hooks.validateModuleForm(form), null, "a complete repeated file list passes validation");
}
hooks.state.testScenarios = {
  available: true,
  loading: false,
  catalog: { schema_version: 2, module_id: "neutral_file_module", scenarios: [] },
  selectedId: "verified_file_scenario",
  verification: { state: "not_run", checks: [] }
};
hooks.state.testScenarioFiles = new Map([
  ["pdbfile:", { fieldId: "pdbfile", repeatIndex: null, file: { name: "verified.pdb" } }]
]);
assert.strictEqual(
  hooks.validateModuleForm(requiredFileForm),
  null,
  "UI2 required-file validation accepts a verified file retained by the selected scenario"
);
hooks.state.testScenarios.selectedId = "";
assert.strictEqual(
  hooks.validateModuleForm(requiredFileForm).control,
  requiredLrfileDisplay,
  "UI2 required-file validation does not exempt a non-scenario form"
);
hooks.state.testScenarioFiles = new Map();
const localFileControl = hooks.renderFileControl({ id: "input_pdbfile", type: "lrfile", required: "true" });
const localFileDisplay = localFileControl.querySelector(".ui2-file-picker input");
const localFilePicker = localFileControl.querySelector(".ui2-native-file");
localFileDisplay.value = "hiv1_gag_charmm27.pdb";
localFilePicker.value = "";
localFilePicker.files = ["hiv1_gag_charmm27.pdb"];
const localFileForm = createNode("form");
localFileForm.appendChild(localFileControl);
assert.strictEqual(
  hooks.collectControlValues(localFileForm, () => true).input_pdbfile,
  "hiv1_gag_charmm27.pdb",
  "UI2 value collection keeps the visible lrfile selection instead of the hidden native file input value"
);
hooks.state.fileReselectionWarnings = {
  "input_pdbfile:": {
    id: "input_pdbfile",
    label: "Coordinate file",
    repeatIndex: null,
    savedValue: "hiv1_gag_charmm27.pdb"
  }
};
const staleLocalFile = hooks.validateModuleForm(localFileForm);
assert.strictEqual(
  staleLocalFile.control,
  localFileDisplay,
  "UI2 rejects a restored local filename until the browser receives a real file or server selection"
);
assert.match(
  staleLocalFile.message,
  /Select the local file again or choose a server file before submitting/,
  "UI2 explains why a restored local filename cannot be submitted"
);
hooks.state.fileReselectionWarnings = {};

function conditionRow(id, type, value) {
  const row = createNode("div");
  row.className = "ui2-field";
  row.dataset.fieldId = id;
  const input = createNode(type === "textarea" ? "textarea" : type === "select" ? "select" : "input");
  input.type = type;
  input.dataset.fieldId = id;
  input.value = value == null ? "" : String(value);
  input.checked = value === true;
  row.appendChild(input);
  return row;
}

assert.strictEqual(hooks.repeatIsCondition("field"), false, "legacy repeat field refs are not condition expressions");
assert.strictEqual(hooks.repeatIsCondition("field:choice"), false, "legacy repeat choice refs are not condition expressions");
assert.strictEqual(hooks.repeatIsCondition("!use_experimental_data"), true, "negated repeats are condition expressions");
assert.strictEqual(hooks.repeatIsCondition("use_experimental_data && neutron_checkbox"), true, "compound repeats are condition expressions");
assert.deepStrictEqual(
  Array.from(hooks.repeatConditionTokens("use_experimental_data && (neutron_checkbox || xray_checkbox)")),
  ["use_experimental_data", "&&", "(", "neutron_checkbox", "||", "xray_checkbox", ")"],
  "UI2 tokenizes nested repeat condition expressions"
);
assert.deepStrictEqual(
  Array.from(hooks.repeatConditionDeps("mode:advanced && use_experimental_data")),
  ["mode", "use_experimental_data"],
  "UI2 extracts repeat condition dependencies without choice suffixes"
);
assert.strictEqual(
  hooks.repeatControllerId("mode:advanced && use_experimental_data"),
  "",
  "UI2 does not treat repeat condition expressions as repeater controller ids"
);
assert.strictEqual(
  hooks.repeatControllerId("mode:advanced"),
  "mode",
  "UI2 keeps legacy repeat choice controller ids"
);
assert.strictEqual(
  hooks.repeatCount({ min: 1, max: 2, default: 1 }, 5),
  2,
  "UI2 repeat counts honor a controller max when one is declared"
);
assert.strictEqual(
  hooks.repeatCount({ min: 1, default: 1 }, 5),
  5,
  "UI2 repeat counts remain open-ended when a controller max is not declared"
);

const useExperimentalRow = conditionRow("use_experimental_data", "checkbox", true);
const neutronRow = conditionRow("neutron_checkbox", "checkbox", false);
const xrayRow = conditionRow("xray_checkbox", "checkbox", true);
const modeRow = conditionRow("mode", "select-one", "advanced");
const titleRow = conditionRow("title", "text", "hello");
const conditionRowsById = new Map([
  ["use_experimental_data", useExperimentalRow],
  ["neutron_checkbox", neutronRow],
  ["xray_checkbox", xrayRow],
  ["mode", modeRow],
  ["title", titleRow]
]);
const activeConditionRows = new Map(Array.from(conditionRowsById.values()).map((row) => [row, true]));
const conditionValues = {
  use_experimental_data: true,
  neutron_checkbox: false,
  xray_checkbox: true,
  mode: "advanced",
  title: "hello"
};
assert.strictEqual(
  hooks.repeatConditionValue("use_experimental_data && (neutron_checkbox || xray_checkbox)", conditionValues, activeConditionRows, conditionRowsById),
  true,
  "UI2 evaluates checkbox OR/AND repeat condition gates"
);
assert.strictEqual(
  hooks.repeatConditionValue("mode:advanced && use_experimental_data", conditionValues, activeConditionRows, conditionRowsById),
  true,
  "UI2 evaluates list-like repeat conditions with field:choice atoms"
);
assert.strictEqual(
  hooks.repeatConditionValue("!neutron_checkbox", conditionValues, activeConditionRows, conditionRowsById),
  true,
  "UI2 evaluates negated checkbox repeat conditions"
);
assert.strictEqual(
  hooks.repeatConditionValue("use_experimental_data:false", conditionValues, activeConditionRows, conditionRowsById),
  false,
  "UI2 rejects checkbox:false at runtime instead of treating it as a valid gate"
);
assert.strictEqual(
  hooks.repeatConditionValue("title", conditionValues, activeConditionRows, conditionRowsById),
  false,
  "UI2 bare repeat condition atoms only pass for checkboxes"
);
assert.strictEqual(
  hooks.repeatConditionValue("missing_checkbox", conditionValues, activeConditionRows, conditionRowsById),
  false,
  "UI2 fails closed when repeat condition dependencies are missing"
);
activeConditionRows.set(useExperimentalRow, false);
assert.strictEqual(
  hooks.repeatConditionValue("use_experimental_data && xray_checkbox", conditionValues, activeConditionRows, conditionRowsById),
  false,
  "UI2 fails closed when a repeat condition dependency is itself hidden"
);
activeConditionRows.set(useExperimentalRow, true);
assert.strictEqual(
  hooks.repeatConditionValue("use_experimental_data && (xray_checkbox", conditionValues, activeConditionRows, conditionRowsById),
  false,
  "UI2 fails closed on malformed repeat condition expressions"
);

const rowConditionFields = new Map([
  ["source_kind", { id: "source_kind", type: "listbox", repeat: "row_count" }],
  ["enabled", { id: "enabled", type: "checkbox", repeat: "row_count" }]
]);
const rowConditionValues = {
  source_kind: ["prepared", "raw", "prepared"],
  enabled: [true, false, true]
};
assert.strictEqual(
  hooks.repeatTableConditionValue("source_kind:prepared", rowConditionValues, rowConditionFields, 0),
  true,
  "UI2 evaluates a row-local listbox condition for the first row"
);
assert.strictEqual(
  hooks.repeatTableConditionValue("source_kind:prepared", rowConditionValues, rowConditionFields, 1),
  false,
  "UI2 evaluates a mixed row-local listbox condition independently per row"
);
assert.strictEqual(
  hooks.repeatTableConditionValue("source_kind:raw && !enabled", rowConditionValues, rowConditionFields, 1),
  true,
  "UI2 evaluates combined row-local listbox and checkbox conditions"
);
rowConditionValues.source_kind[1] = "prepared";
assert.strictEqual(
  hooks.repeatTableConditionValue("source_kind:prepared", rowConditionValues, rowConditionFields, 1),
  true,
  "UI2 reevaluates the changed row choice without changing other rows"
);

const repeatScope = createNode("form");
const repeatRow = createNode("div");
repeatRow.className = "ui2-field ui2-tableized-repeater";
repeatRow._ui2RepeatTableController = { id: "xray_experimental_number_contrast_points", min: 1, default: 1 };
repeatRow._ui2RepeatTableFields = [{ id: "xray_experimental_data_file_array", type: "text", label: "X-ray experimental data file" }];
repeatRow._ui2RepeatListField = repeatRow._ui2RepeatTableFields[0];
const repeatListBody = createNode("div");
repeatListBody.className = "ui2-repeat-list-body";
repeatRow.appendChild(repeatListBody);
repeatScope.appendChild(repeatRow);
hooks.updateRepeatTables(
  repeatScope,
  { xray_experimental_number_contrast_points: 2 },
  new Map([[repeatRow, true]])
);
assert.strictEqual(
  repeatListBody.children.length,
  2,
  "UI2 builds repeated file rows while the compound controller is active"
);
hooks.updateRepeatTables(
  repeatScope,
  { xray_experimental_number_contrast_points: 2 },
  new Map([[repeatRow, false]])
);
assert.strictEqual(
  repeatListBody.children.length,
  0,
  "UI2 clears repeated file rows when the compound controller becomes inactive"
);
assert.deepStrictEqual(
  hooks.repeatTableFields([
    { id: "region_label", type: "label", label: "Region", repeat: "number_flexible_regions" },
    { id: "move_type", type: "listbox", label: "move type", repeat: "number_flexible_regions" },
    { id: "flexible_region", type: "text", label: "flexible region", repeat: "number_flexible_regions" }
  ]).map((field) => field.id),
  ["move_type", "flexible_region"],
  "UI2 excludes layout labels from tableized repeat columns"
);

function ui2MultiColumnRepeatForm() {
  const form = createNode("form");
  form.id = "ui2-form";

  const runRow = createNode("div");
  runRow.className = "ui2-field";
  runRow.dataset.fieldId = "run_name";
  const runName = createNode("input");
  runName.type = "text";
  runName.dataset.fieldId = "run_name";
  runName.value = "run_0";
  runRow.appendChild(runName);
  form.appendChild(runRow);

  const controllerRow = createNode("div");
  controllerRow.className = "ui2-field ui2-tableized-repeater";
  controllerRow.dataset.fieldId = "number_contrast_points";
  const controller = createNode("input");
  controller.type = "number";
  controller.dataset.fieldId = "number_contrast_points";
  controller.value = "4";
  controllerRow.appendChild(controller);
  controllerRow._ui2RepeatTableController = {
    id: "number_contrast_points",
    type: "integer",
    min: 1,
    default: 4
  };
  controllerRow._ui2RepeatTableFields = [
    { id: "d2o_fraction", type: "float", default: ["0.0", "0.2", "0.85", "1.0"] },
    { id: "total_concentration", type: "float", default: ["7.7", "7.7", "7.7", "7.7"] },
    { id: "total_concentration_error", type: "float", default: ["0.4", "0.4", "0.4", "0.4"] },
    { id: "i_zero", type: "float", default: ["0.85", "0.534", "0.013", "0.095"] },
    { id: "i_zero_error", type: "float", default: ["0.01", "0.044", "0.003", "0.002"] }
  ];
  const table = createNode("table");
  table.className = "ui2-repeat-table";
  const tbody = createNode("tbody");
  table.appendChild(tbody);
  controllerRow.appendChild(table);
  form.appendChild(controllerRow);
  document.body.appendChild(form);
  return { form, runName, controller, controllerRow, tbody };
}

document.body.children = [];
hooks.state.module = {
  fields: [
    { id: "run_name", type: "text", default: "run_0" },
    { id: "number_contrast_points", type: "integer", default: 4, min: 1, repeater: "true", tableize: "true" },
    { id: "d2o_fraction", type: "float", default: ["0.0", "0.2", "0.85", "1.0"], repeat: "number_contrast_points" },
    { id: "total_concentration", type: "float", default: ["7.7", "7.7", "7.7", "7.7"], repeat: "number_contrast_points" },
    { id: "total_concentration_error", type: "float", default: ["0.4", "0.4", "0.4", "0.4"], repeat: "number_contrast_points" },
    { id: "i_zero", type: "float", default: ["0.85", "0.534", "0.013", "0.095"], repeat: "number_contrast_points" },
    { id: "i_zero_error", type: "float", default: ["0.01", "0.044", "0.003", "0.002"], repeat: "number_contrast_points" }
  ]
};
const multiRepeat = ui2MultiColumnRepeatForm();
hooks.applyInputPayload({
  run_name: "run_33",
  number_contrast_points: "4",
  d2o_fraction: ["0.0", "0.15", "0.85", "1.0"],
  total_concentration: ["7.7", "7.7", "7.7", "7.7"],
  total_concentration_error: ["0.4", "0.4", "0.4", "0.4"],
  i_zero: ["0.85", "0.534", "0.013", "0.095"],
  i_zero_error: ["0.01", "0.044", "0.003", "0.002"]
});
assert.strictEqual(multiRepeat.runName.value, "run_33", "UI2 reattach restores scalar values before repeated table replay");
assert.strictEqual(multiRepeat.tbody.rows.length, 4, "UI2 reattach builds the repeated table row count from saved input");
assert.strictEqual(
  multiRepeat.tbody.rows[1].children[0].children[0].value,
  "0.15",
  "UI2 reattach preserves changed values in plain tableized repeaters"
);
multiRepeat.runName.value = "mutated";
multiRepeat.controller.value = "4";
multiRepeat.tbody.rows[1].children[0].children[0].value = "0.15";
hooks.resetModuleForm(multiRepeat.form);
assert.strictEqual(multiRepeat.runName.value, "run_0", "UI2 reset restores scalar module defaults");
assert.strictEqual(
  multiRepeat.tbody.rows[1].children[0].children[0].value,
  "0.2",
  "UI2 reset restores tableized repeater defaults instead of blanking saved values"
);

const resetPlot = createNode("div");
resetPlot.dataset.outputFieldId = "lineplot";
resetPlot.dataset.outputType = "plotly";
resetPlot._ui2PlotlyLastFigure = { data: [{ x: [1], y: [2] }], layout: {} };
multiRepeat.form.appendChild(resetPlot);
hooks.state.activeJob = { uuid: "completed-run", timer: 1 };
hooks.resetModuleForm(multiRepeat.form);
assert.strictEqual(hooks.state.activeJob, null, "UI2 reset cancels a reattached job delivery loop");
assert.strictEqual(
  resetPlot._ui2PlotlyLastFigure,
  undefined,
  "UI2 reset drops a cached Plotly figure so a workbench resize cannot redraw old output"
);
document.body.children = [];

{
  const previous = hooks.state.module;
  const fields = [
    { id: "source", role: "input", type: "lrfile", required: "true" },
    { id: "optional", role: "input", type: "lrfile", repeat: "mode:extra" },
    { id: "attachment", role: "input", type: "lrfile", repeat: "count" }
  ];
  hooks.state.module = { fields };
  const form = createNode("form");
  form.id = "ui2-form";
  document.body.appendChild(form);
  function choose(field, repeatTableIndex) {
    const control = hooks.renderFileControl(field, { repeatTableIndex });
    form.appendChild(control);
    const picker = control.querySelector(".ui2-native-file");
    const display = control.querySelector(".ui2-file-picker input");
    const file = new context.File([], field.id + ".txt");
    // A browser clears FileList when value is cleared and ignores an unchanged selection.
    picker.files = [];
    Object.defineProperty(picker, "value", {
      get() { return this.files[0]?.name || ""; },
      set(value) { assert.strictEqual(value, ""); this.files = []; }
    });
    function select() {
      if (picker.files[0] === file) return;
      picker.files = [file];
      picker.dispatchEvent(new context.Event("change"));
    }
    select();
    assert.strictEqual(display.value, file.name);
    return { picker, display, select };
  }
  const source = choose(fields[0]);
  const optional = choose(fields[1]);
  const rows = [choose(fields[2], 0), choose(fields[2], 1)];
  const before = hooks.buildSubmitFormData(form, "before-reset");
  assert.deepStrictEqual(before.get("optional"), ["optional.txt"]);
  assert.deepStrictEqual(before.get("count-attachment-1"), ["attachment.txt"]);
  optional.picker.disabled = true;
  hooks.resetModuleForm(form);
  for (const { picker, display } of [source, optional, ...rows]) {
    assert.strictEqual(display.value, "", "reset clears the displayed filename");
    assert.strictEqual(picker.files.length, 0, "reset clears the native file selection");
  }
  assert.strictEqual(hooks.validateModuleForm(form).control, source.display, "reset requires a new file");
  optional.picker.disabled = false;
  source.select();
  assert.strictEqual(source.display.value, "source.txt", "the same file can be reselected after reset");
  assert.strictEqual(hooks.validateModuleForm(form), null);
  hooks.syncValues(form);
  const payload = hooks.buildSubmitFormData(form, "reset-test");
  assert.deepStrictEqual(payload.get("source"), ["source.txt"]);
  assert(!payload.get("optional")?.includes("optional.txt"), "no stale conditional upload");
  assert.strictEqual(payload.get("count-attachment-0"), undefined, "no stale first-row upload");
  assert.strictEqual(payload.get("count-attachment-1"), undefined, "no stale second-row upload");
  form.remove();
  hooks.state.module = previous;
}

function ui2FormControl(form, fieldId, value, repeatIndex) {
  const control = createNode("input");
  control.type = "text";
  control.dataset.fieldId = fieldId;
  control.value = value == null ? "" : String(value);
  if (repeatIndex !== undefined) {
    control.dataset.repeatTableField = fieldId;
    control.dataset.repeatTableIndex = String(repeatIndex);
  }
  control.closest = function(selector) {
    if (selector === "#ui2-form") {
      return form;
    }
    return null;
  };
  form.appendChild(control);
  return control;
}

const deferredActionForm = createNode("form");
deferredActionForm.id = "ui2-form";
const deferredActionControl = ui2FormControl(
  deferredActionForm, "deferred_repeater_metadata", ""
);
const viewBeforeDeferredAction = hooks.state.view;
hooks.state.view = { renderer: "react-workbench" };
hooks.state.pendingInputValues = {};
hooks.deferUnavailableReactWorkbenchInput(
  "deferred_repeater_metadata", ["0.25", "0.75"], 0
);
assert.deepEqual(
  hooks.state.pendingInputValues.deferred_repeater_metadata,
  ["0.25", "0.75"],
  "UI2 retains action values for a repeater field whose React section is not mounted"
);
const querySelectorAllBeforeDeferredAction = document.querySelectorAll;
document.querySelectorAll = function(selector) {
  return selector === '[data-field-id="deferred_repeater_metadata"]'
    ? [deferredActionControl]
    : [];
};
hooks.applyPendingReactWorkbenchInputValues();
document.querySelectorAll = querySelectorAllBeforeDeferredAction;
hooks.state.view = viewBeforeDeferredAction;
assert.strictEqual(
  deferredActionControl.value,
  "0.25",
  "UI2 hydrates the first mounted repeater control from deferred action values"
);
assert.ok(
  !Object.prototype.hasOwnProperty.call(
    hooks.state.pendingInputValues, "deferred_repeater_metadata"
  ),
  "UI2 clears a deferred action value after its repeater control mounts"
);

const delayedDependencyForm = createNode("form");
delayedDependencyForm.id = "ui2-form";
const mountedMode = ui2FormControl(delayedDependencyForm, "analysis_mode", "basic");
const moduleBeforeDelayedDependency = hooks.state.module;
const viewBeforeDelayedDependency = hooks.state.view;
const getElementByIdBeforeDelayedDependency = document.getElementById;
const querySelectorAllBeforeDelayedDependency = document.querySelectorAll;
hooks.state.module = {
  fields: [
    { id: "analysis_mode", type: "listbox", repeater: "true" },
    { id: "advanced_options", type: "checkbox", repeater: "true", repeat: "analysis_mode:advanced" },
    { id: "advanced_value", type: "text", repeat: "advanced_options" }
  ]
};
hooks.state.view = { renderer: "react-workbench" };
hooks.state.pendingInputValues = {};
document.getElementById = (id) => id === "ui2-form"
  ? delayedDependencyForm
  : null;
document.querySelectorAll = (selector) => {
  if (selector === '[data-field-id="analysis_mode"]') return [mountedMode];
  return [];
};
hooks.applyInputPayload({
  analysis_mode: "advanced",
  advanced_options: true,
  advanced_value: "saved advanced value"
});
assert.strictEqual(
  mountedMode.value,
  "advanced",
  "UI2 immediately restores an available dependency controller"
);
assert.strictEqual(
  hooks.state.pendingInputValues.advanced_options,
  true,
  "UI2 defers an unavailable dependency controller in a conditional React section"
);
assert.strictEqual(
  hooks.state.pendingInputValues.advanced_value,
  "saved advanced value",
  "UI2 keeps the unavailable child value with its deferred controller"
);

const delayedAdvancedToggle = ui2FormControl(delayedDependencyForm, "advanced_options", "");
delayedAdvancedToggle.type = "checkbox";
delayedAdvancedToggle.checked = false;
const delayedAdvancedValue = ui2FormControl(delayedDependencyForm, "advanced_value", "default value");
document.querySelectorAll = (selector) => {
  if (selector === '[data-field-id="analysis_mode"]') return [mountedMode];
  if (selector === '[data-field-id="advanced_options"]') return [delayedAdvancedToggle];
  if (selector === '[data-field-id="advanced_value"]') return [delayedAdvancedValue];
  return [];
};
hooks.applyPendingReactWorkbenchInputValues();
assert.strictEqual(
  delayedAdvancedToggle.checked,
  true,
  "UI2 hydrates a saved true value after the delayed dependency controller mounts"
);
assert.strictEqual(
  delayedAdvancedValue.value,
  "saved advanced value",
  "UI2 hydrates the delayed child value after its conditional section mounts"
);
assert.deepStrictEqual(
  hooks.state.pendingInputValues,
  {},
  "UI2 clears delayed controller and child values only after successful hydration"
);
hooks.applyInputPayload({ advanced_options: false });
assert.strictEqual(
  delayedAdvancedToggle.checked,
  false,
  "UI2 preserves a saved false value for an already mounted dependency controller"
);
assert.deepStrictEqual(
  hooks.state.pendingInputValues,
  {},
  "UI2 does not defer a dependency controller that was restored immediately"
);
document.getElementById = getElementByIdBeforeDelayedDependency;
document.querySelectorAll = querySelectorAllBeforeDelayedDependency;
hooks.state.module = moduleBeforeDelayedDependency;
hooks.state.view = viewBeforeDelayedDependency;

function ui2IntegerpairMatrixRow() {
  const matrixField = {
    id: "matrix_value",
    type: "text",
    default: [
      ["default 11", "default 12"],
      ["default 21", "default 22"],
      ["default 31", "default 32"]
    ]
  };
  const matrixRow = createNode("div");
  matrixRow.className = "ui2-field ui2-tableized-repeater";
  matrixRow.dataset.fieldId = "pair_grid";
  matrixRow._ui2RepeatTableController = {
    id: "pair_grid",
    type: "integerpair",
    calc: "row_count,column_count",
    headers: {
      corner: "row",
      row: ["row_label"],
      column: ["column_label"]
    }
  };
  matrixRow._ui2RepeatTableFields = [matrixField];
  const matrixWrap = createNode("div");
  matrixWrap.className = "ui2-matrix-wrap";
  matrixWrap._ui2RepeatMatrixField = matrixField;
  const matrixTable = createNode("table");
  matrixTable.className = "ui2-matrix-table";
  matrixWrap.appendChild(matrixTable);
  matrixRow.appendChild(matrixWrap);
  return { matrixRow, matrixTable };
}

const matrixReplayScope = createNode("form");
const matrixReplay = ui2IntegerpairMatrixRow();
matrixReplayScope.appendChild(matrixReplay.matrixRow);
hooks.updateRepeatTables(
  matrixReplayScope,
  {
    row_count: "3",
    column_count: "2",
    row_label: ["sample A", "sample B", "sample C"],
    column_label: ["component alpha", "component beta"],
    matrix_value: [
      ["A alpha", "A beta"],
      ["B alpha", "B beta"],
      ["C alpha", "C beta"]
    ]
  },
  new Map([[matrixReplay.matrixRow, true]])
);
assert.strictEqual(
  matrixReplay.matrixTable.children[0].children[1].textContent,
  "component alpha",
  "UI2 renders integerpair column headers from saved source arrays"
);
assert.strictEqual(
  matrixReplay.matrixTable.children[3].children[0].textContent,
  "sample C",
  "UI2 renders integerpair row headers from saved source arrays"
);
assert.strictEqual(
  matrixReplay.matrixTable.children[2].children[2].children[0].value,
  "B beta",
  "UI2 renders integerpair cell values from saved nested arrays"
);

const savedJobForm = createNode("form");
savedJobForm.id = "ui2-form";
document.body.appendChild(savedJobForm);
ui2FormControl(savedJobForm, "row_count", "1");
ui2FormControl(savedJobForm, "column_count", "1");
ui2FormControl(savedJobForm, "row_label", "", 0);
ui2FormControl(savedJobForm, "row_label", "", 1);
ui2FormControl(savedJobForm, "row_label", "", 2);
ui2FormControl(savedJobForm, "column_label", "", 0);
ui2FormControl(savedJobForm, "column_label", "", 1);
const savedJobMatrix = ui2IntegerpairMatrixRow();
savedJobForm.appendChild(savedJobMatrix.matrixRow);
hooks.applyInputPayload({
  row_count: "3",
  column_count: "2",
  row_label: ["saved row 1", "saved row 2", "saved row 3"],
  column_label: ["saved column 1", "saved column 2"]
});
assert.strictEqual(
  savedJobMatrix.matrixTable.children[0].children[1].textContent,
  "saved column 1",
  "UI2 reattach replay refreshes integerpair column labels"
);
assert.strictEqual(
  savedJobMatrix.matrixTable.children[2].children[0].textContent,
  "saved row 2",
  "UI2 reattach replay refreshes integerpair row labels"
);

const outputSection = createNode("section");
outputSection.id = "ui2-output-section";
const outputBody = createNode("div");
outputBody.className = "ui2-section-body";
const emptyOutputMessage = createNode("p");
emptyOutputMessage.className = "ui2-help";
emptyOutputMessage.textContent = "No outputs declared.";
outputBody.appendChild(emptyOutputMessage);
outputSection.appendChild(outputBody);
document.body.appendChild(outputSection);
hooks.applyRuntimePayload({
  _textarea: "apps sassie3\\nCommand line fixes possible",
  jobintegrityreport: "Errors present.\\n\\n"
});
assert.strictEqual(
  document.querySelector('[data-output-field-id="_textarea"]').textContent,
  "apps sassie3\\nCommand line fixes possible",
  "UI2 renders backend _textarea payloads even when the module declares no outputs"
);
assert.strictEqual(
  document.querySelector('[data-output-field-id="jobintegrityreport"]').textContent,
  "Errors present.\\n\\n",
  "UI2 creates a fallback output row for undeclared backend result keys"
);
assert.strictEqual(
  outputBody.querySelectorAll(".ui2-help").length,
  0,
  "UI2 removes the no-outputs placeholder when backend output arrives"
);
document.body.children = [];

hooks.beginRuntimeOutputContext("pdb_scan");
const pdbScanToken = hooks.runtimeOutputToken();
hooks.applyRuntimePayload({ sasoutput2: "PDBScan completed output" }, pdbScanToken);
assert.strictEqual(
  hooks.state.runtimeOutputs.sasoutput2,
  "PDBScan completed output",
  "UI2 runtime output cache stores declared output values inside the active module context"
);
hooks.beginRuntimeOutputContext("pdb_rx");
assert.strictEqual(
  Object.prototype.hasOwnProperty.call(hooks.state.runtimeOutputs, "sasoutput2"),
  false,
  "UI2 module navigation clears cached outputs even when the next module reuses an output id"
);
hooks.applyRuntimePayload({ sasoutput2: "Late PDBScan output" }, pdbScanToken);
assert.strictEqual(
  Object.prototype.hasOwnProperty.call(hooks.state.runtimeOutputs, "sasoutput2"),
  false,
  "UI2 ignores stale runtime payloads from the previous module context"
);
const pdbRxToken = hooks.runtimeOutputToken();
hooks.applyRuntimePayload({ sasoutput2: "PDBRx output" }, pdbRxToken);
assert.strictEqual(
  hooks.state.runtimeOutputs.sasoutput2,
  "PDBRx output",
  "UI2 accepts reused output ids when the payload belongs to the active module context"
);
hooks.beginJobOutputContext("monomer_monte_carlo", "mmc-run-1");
const mmcRunOneToken = hooks.runtimeOutputToken();
hooks.applyRuntimePayload({ progress_html: "MMC run one" }, mmcRunOneToken);
hooks.state.lastLegacyMessageKey = "warning.png\\nRepeated validation error\\n";
hooks.beginJobOutputContext("monomer_monte_carlo", "mmc-run-2");
assert.strictEqual(
  hooks.state.lastLegacyMessageKey,
  "",
  "starting a new job permits the same backend warning to be shown again"
);
hooks.applyRuntimePayload({ progress_html: "Late MMC run one" }, mmcRunOneToken);
assert.strictEqual(
  Object.prototype.hasOwnProperty.call(hooks.state.runtimeOutputs, "progress_html"),
  false,
  "UI2 ignores stale payloads from an earlier job in the same module"
);
hooks.applyRuntimePayload({ progress_html: "MMC run two" });
assert.strictEqual(
  hooks.state.runtimeOutputs.progress_html,
  "MMC run two",
  "UI2 accepts payloads from the current job context without changing declared output ids"
);
assert.strictEqual(
  JSON.stringify(hooks.legacyMessageFromPayload({
    error: "Experimental input was rejected",
    _textarea: "Experimental input was rejected\\nq values must be strictly increasing"
  })),
  JSON.stringify({
    icon: "warning.png",
    text: "Experimental input was rejected",
    ptext: "q values must be strictly increasing"
  }),
  "a final backend error retains its standard textarea diagnostic as durable dialog detail"
);
assert.strictEqual(
  hooks.legacyErrorDetail(
    { _textarea: "Experimental input was rejected" },
    "Experimental input was rejected"
  ),
  "",
  "a final backend error does not repeat an identical title as dialog detail"
);
assert.strictEqual(
  hooks.legacyMessageDedupeKey({
    icon: "warning.png",
    text: "q values must be strictly increasing"
  }),
  hooks.legacyMessageDedupeKey({
    icon: "warning.png",
    text: "Experimental input was rejected",
    ptext: "q values must be strictly increasing"
  }),
  "transient and durable forms of the same job warning share one dialog identity"
);
document.body.children = [];

const nglPayload = hooks.parseNglPayload(JSON.stringify({
  loadname: "results/users/Joseph/no_project_specified/run_0/monomer_monte_carlo/movie.pdb",
  loadparams: { ext: "pdb" },
  representations: [{ type: "cartoon", params: { color: "blue" } }]
}));
assert.strictEqual(
  nglPayload.loadname,
  "results/users/Joseph/no_project_specified/run_0/monomer_monte_carlo/movie.pdb",
  "UI2 parses legacy NGL JSON payloads without falling back to raw text"
);
assert.strictEqual(
  hooks.normalizeNglLoadName(nglPayload.loadname),
  "../results/users/Joseph/no_project_specified/run_0/monomer_monte_carlo/movie.pdb",
  "UI2 rebases legacy result-relative NGL paths out of the ui2 subdirectory"
);
assert.strictEqual(
  hooks.normalizeNglLoadName("../results/users/Joseph/model.pdb"),
  "../results/users/Joseph/model.pdb",
  "UI2 does not double-prefix already rebased NGL paths"
);
assert.deepStrictEqual(
  hooks.nglPlacementComponents({ components: [
    { id: "a", label: "Anchor", loadname: "a.pdb", locked: true },
    { id: "b", label: "Moving", loadname: "b.psf",
      trajectory: { loadname: "b.pdb", loadparams: { ext: "pdb", asTrajectory: true } },
      initial_transform: [
      1, 0, 0, 4, 0, 1, 0, 5, 0, 0, 1, 6, 0, 0, 0, 1
    ] }
  ] }).map((item) => [item.id, item.locked, item.initial_transform[3],
    item.trajectory?.loadparams?.asTrajectory || false]),
  [["a", true, 0, false], ["b", false, 4, true]],
  "UI2 normalizes placement components, including optional coordinate sources"
);
assert.strictEqual(
  JSON.stringify(hooks.multiplyNglTransforms(
    hooks.nglTranslationTransform(2, -3, 4),
    hooks.nglRotationTransform("z", Math.PI / 2)
  ).map((value) => (Math.round(value * 1e10) / 1e10) || 0)),
  JSON.stringify([0, -1, 0, 2, 1, 0, 0, -3, 0, 0, 1, 4, 0, 0, 0, 1]),
  "UI2 composes row-major rigid placement matrices without changing their interchange format"
);
const placementGuides = hooks.nglPlacementGuides({ placement_guides: [{
  id: "join-1", label: "Anchor C to Moving N",
  from: { component_id: "a", atom_index: 4 },
  to: { component_id: "b", atom_index: 7 },
  target_distance_angstrom: 1.33,
  warning_distance_angstrom: 8,
  maximum_distance_angstrom: 10
}] }, hooks.nglPlacementComponents({ components: [
  { id: "a", loadname: "a.pdb" }, { id: "b", loadname: "b.pdb" }
] }));
assert.deepStrictEqual(
  [placementGuides[0].from.atom_index, placementGuides[0].to.atom_index],
  [4, 7],
  "UI2 accepts capability-gated generic placement guide endpoints"
);
assert.strictEqual(
  JSON.stringify(hooks.nglTransformPoint([
    1, 0, 0, 4, 0, 1, 0, 5, 0, 0, 1, 6, 0, 0, 0, 1
  ], [1, 2, 3])),
  JSON.stringify([5, 7, 9]),
  "UI2 applies component transforms to placement-guide atom positions"
);
assert.strictEqual(hooks.nglPlacementGuideStatus(7, placementGuides[0]), "plausible");
assert.strictEqual(hooks.nglPlacementGuideStatus(9, placementGuides[0]), "stretched");
assert.strictEqual(hooks.nglPlacementGuideStatus(11, placementGuides[0]), "out of reach");
assert.strictEqual(
  JSON.stringify(hooks.nglRepresentationSpecs(nglPayload)),
  JSON.stringify([{ name: "cartoon", type: "cartoon", params: { color: "blue" } }]),
  "UI2 preserves legacy NGL representation specs"
);
assert.strictEqual(
  JSON.stringify(hooks.nglRepresentationSpecs({ loadname: "model.pdb" })),
  JSON.stringify([{ name: "cartoon", type: "cartoon", params: {} }]),
  "UI2 defaults NGL payloads to the legacy cartoon representation"
);
assert.strictEqual(
  hooks.nglRepresentationKey({ type: "cartoon", params: { sele: "bfactor > 0.5" } }, 1),
  "cartoon:bfactor > 0.5:1",
  "UI2 keeps selection-specific NGL representation handles distinct"
);
assert.strictEqual(
  hooks.nglRepresentationStoreKey({ type: "cartoon", params: { sele: "protein" } }, 0, false),
  "cartoon",
  "UI2 keeps simple selected NGL payloads on generic button keys"
);
assert.strictEqual(
  hooks.nglRepresentationStoreKey({ type: "cartoon", params: { sele: "protein" } }, 0, true),
  "cartoon:protein:0",
  "UI2 keeps layered selected NGL payloads on distinct layer keys"
);

const psfPdbPayload = {
  loadname: "results/users/Joseph/component.psf",
  loadparams: { ext: "psf" },
  trajectory: {
    loadname: "results/users/Joseph/component.pdb",
    loadparams: { ext: "pdb", asTrajectory: true }
  }
};
assert.strictEqual(
  hooks.nglIsPsfPdbPair(psfPdbPayload),
  true,
  "UI2 recognizes an explicit PSF topology paired with a PDB structure"
);
assert.strictEqual(
  hooks.nglIsPsfPdbPair({
    loadname: "results/reference.pdb",
    loadparams: { ext: "pdb" },
    trajectory: { loadname: "results/accepted.dcd", loadparams: { ext: "dcd" } }
  }),
  false,
  "ordinary structure and trajectory payloads retain the generic NGL path"
);
const inferredPdbBondStore = { count: 12 };
const exactPsfBondStore = { count: 10 };
const pdbBackboneBondStore = { count: 3 };
const psfBondApplyCalls = [];
const displayedPdbComponent = {
  stage: {},
  structure: {
    atomCount: 4,
    bondStore: inferredPdbBondStore,
    backboneBondStore: pdbBackboneBondStore,
    finalizeBonds() { psfBondApplyCalls.push("finalize"); }
  },
  rebuildRepresentations() { psfBondApplyCalls.push("rebuild"); }
};
hooks.applyNglPsfBondTopology(displayedPdbComponent, {
  atomCount: 4,
  bondStore: exactPsfBondStore
});
assert.strictEqual(
  displayedPdbComponent.structure.bondStore,
  exactPsfBondStore,
  "PSF/PDB display replaces PDB-inferred chemical bonds with the exact PSF table"
);
assert.strictEqual(
  displayedPdbComponent.structure.backboneBondStore,
  pdbBackboneBondStore,
  "PSF/PDB display preserves the PDB parser's backbone links and display metadata"
);
assert.deepStrictEqual(
  psfBondApplyCalls,
  ["finalize", "rebuild"],
  "PSF/PDB display finalizes the substituted bonds before rebuilding representations"
);
assert.throws(
  () => hooks.applyNglPsfBondTopology({
    structure: { atomCount: 3, finalizeBonds() {} }
  }, { atomCount: 4, bondStore: exactPsfBondStore }),
  /PDB structure atom count \\(3\\) does not match PSF topology atom count \\(4\\)/,
  "PSF/PDB display fails clearly when atom ordering cannot be reconciled by count"
);

const psfPdbLoadCalls = [];
const loadedPdbComponent = {
  structure: { atomCount: 1, bondStore: {}, finalizeBonds() {} }
};
const loadedPsfTopology = { atomCount: 1, bondStore: { exact: true } };
window.NGL = {
  autoLoad(loadname, options) {
    psfPdbLoadCalls.push(["topology", loadname, options]);
    return Promise.resolve(loadedPsfTopology);
  }
};
hooks.loadNglPsfPdbComponent({
  loadFile(loadname, options) {
    psfPdbLoadCalls.push(["display", loadname, options]);
    return Promise.resolve(loadedPdbComponent);
  }
}, psfPdbPayload).then((component) => {
  assert.strictEqual(component, loadedPdbComponent, "PSF/PDB loading returns the displayed PDB component");
  assert.strictEqual(
    JSON.stringify(psfPdbLoadCalls),
    JSON.stringify([
      ["display", "../results/users/Joseph/component.pdb", { ext: "pdb" }],
      ["topology", "../results/users/Joseph/component.psf", { ext: "psf" }]
    ]),
    "PSF/PDB loading parses the PDB as the displayed structure and the PSF only as topology"
  );
  assert.strictEqual(
    component.structure.bondStore,
    loadedPsfTopology.bondStore,
    "PSF/PDB loading applies exact topology bonds to the displayed PDB"
  );
});

const parsedTrajectoryFrames = { kind: "parsed-dcd-frames" };
const trajectoryLoadCalls = [];
const trajectoryAttachCalls = [];
window.NGL = {
  autoLoad(loadname, options) {
    trajectoryLoadCalls.push([loadname, options]);
    return Promise.resolve(parsedTrajectoryFrames);
  }
};
const placementCoordinateApplyCalls = [];
const placementCoordinateFrames = [new Float32Array([1, 2, 3])];
const placementChemicalBondStore = { count: 22 };
const placementBackboneBondStore = { count: 1 };
window.NGL.autoLoad = (loadname, options) => {
  trajectoryLoadCalls.push([loadname, options]);
  return Promise.resolve({
    frames: placementCoordinateFrames,
    backboneBondStore: placementBackboneBondStore,
    atomSetDict: { backbone: { clone() { return { source: "backbone-dict" }; } } },
    atomSetCache: { __backbone: { clone() { return { source: "backbone-cache" }; } } }
  });
};
const placementTopologyStructure = {
    atomCount: 1,
    bondStore: placementChemicalBondStore,
    atomSetDict: {},
    atomSetCache: {},
    updatePosition(coordinates) { placementCoordinateApplyCalls.push(["position", coordinates]); },
    refreshPosition() { placementCoordinateApplyCalls.push(["refresh"]); }
};
hooks.attachNglPlacementCoordinates({
  structure: placementTopologyStructure,
  rebuildRepresentations() { placementCoordinateApplyCalls.push(["rebuild"]); }
}, {
  loadname: "results/users/Joseph/component.pdb",
  loadparams: { ext: "pdb", asTrajectory: true }
}).then(() => {
  assert.strictEqual(
    JSON.stringify(trajectoryLoadCalls.shift()),
    JSON.stringify(["../results/users/Joseph/component.pdb", { ext: "pdb", asTrajectory: true }]),
    "placement coordinate sources are parsed through NGL autoLoad"
  );
  assert.strictEqual(
    placementCoordinateApplyCalls[0][1], placementCoordinateFrames[0],
    "placement applies the first parsed PDB frame to the independently loaded topology"
  );
  assert.strictEqual(
    placementTopologyStructure.backboneBondStore, placementBackboneBondStore,
    "placement retains PSF chemical bonds while adopting the PDB backbone display links"
  );
  assert.strictEqual(
    placementTopologyStructure.bondStore, placementChemicalBondStore,
    "placement does not replace the PSF chemical bond table"
  );
  assert.deepStrictEqual(
    placementTopologyStructure.atomSetDict.backbone, { source: "backbone-dict" },
    "placement adopts a cloned PDB backbone atom mask"
  );
  assert.strictEqual(
    JSON.stringify(placementCoordinateApplyCalls.slice(1)),
    JSON.stringify([["refresh"], ["rebuild"]]),
    "placement refreshes topology bounds and rebuilds representations"
  );
});
assert.throws(
  () => hooks.applyNglParsedPdbCoordinates({
    structure: { atomCount: 2, updatePosition() {} }
  }, { frames: [new Float32Array([1, 2, 3])] }),
  /coordinate atom count \\(1\\) does not match topology atom count \\(2\\)/,
  "separate PDB coordinates fail clearly when their atom count differs from the topology"
);
window.NGL.autoLoad = (loadname, options) => {
  trajectoryLoadCalls.push([loadname, options]);
  return Promise.resolve(parsedTrajectoryFrames);
};
const trajectoryOutput = {
  dataset: {},
  _ui2NglRenderRevision: 17
};
const trajectoryComponent = {
  addTrajectory(frames, options) {
    trajectoryAttachCalls.push([frames, options]);
    return { trajectory: {} };
  }
};
hooks.attachNglFileTrajectory(
  trajectoryOutput,
  trajectoryComponent,
  { loadname: "results/users/Joseph/run_0/accepted.dcd", loadparams: { ext: "dcd" } },
  17
).then(() => {
  assert.strictEqual(
    JSON.stringify(trajectoryLoadCalls),
    JSON.stringify([["../results/users/Joseph/run_0/accepted.dcd", { ext: "dcd" }]]),
    "UI2 parses a URL-backed DCD through NGL autoLoad before attachment"
  );
  assert.strictEqual(
    JSON.stringify(trajectoryAttachCalls),
    JSON.stringify([[parsedTrajectoryFrames, {}]]),
    "UI2 leaves genuine parsed trajectory objects intact for StructureComponent"
  );
});

const embeddedTrajectoryAttachCalls = [];
const embeddedTrajectoryOutput = { _ui2NglRenderRevision: 18 };
const embeddedTrajectoryComponent = {
  structure: { frames: [new Float32Array([0, 0, 0])] },
  addTrajectory(...args) {
    embeddedTrajectoryAttachCalls.push(args);
    return { trajectory: {} };
  }
};
hooks.attachNglEmbeddedTrajectory(
  embeddedTrajectoryOutput,
  embeddedTrajectoryComponent,
  { loadparams: { ext: "pdb", asTrajectory: true } },
  18
);
assert.strictEqual(
  JSON.stringify(embeddedTrajectoryAttachCalls),
  JSON.stringify([[]]),
  "UI2 activates a bounded multi-model PDB through NGL's embedded StructureTrajectory path"
);
const optedEmbeddedTrajectoryAttachCalls = [];
const optedEmbeddedTrajectoryOutput = {
  _ui2NglRenderRevision: 19,
  _ui2NglViewerConfig: { trajectory: { superpose: false } }
};
const optedEmbeddedTrajectoryComponent = {
  structure: { frames: [new Float32Array([0, 0, 0])] },
  addTrajectory(...args) {
    optedEmbeddedTrajectoryAttachCalls.push(args);
    return { trajectory: {} };
  }
};
hooks.attachNglEmbeddedTrajectory(
  optedEmbeddedTrajectoryOutput,
  optedEmbeddedTrajectoryComponent,
  { loadparams: { ext: "pdb", asTrajectory: true } },
  19
);
assert.strictEqual(
  optedEmbeddedTrajectoryAttachCalls.length,
  1,
  "UI2 attaches an opted embedded trajectory once"
);
assert.strictEqual(
  optedEmbeddedTrajectoryAttachCalls[0][0],
  undefined,
  "UI2 retains NGL's embedded StructureTrajectory source when configuring it"
);
assert.strictEqual(
  JSON.stringify(optedEmbeddedTrajectoryAttachCalls[0][1]),
  JSON.stringify({ superpose: false }),
  "UI2 applies a module-declared trajectory superposition policy"
);
assert.strictEqual(
  hooks.nglTrajectoryFrameCount({ numframes: 100 }),
  100,
  "UI2 reads NGL StructureTrajectory's native numframes field"
);
assert.strictEqual(
  hooks.nglTrajectoryFrameCount({ frameCount: 5 }),
  5,
  "UI2 remains compatible with trajectory adapters exposing frameCount"
);

const densityDefaultsPayload = {
  representationParams: { opacity: 0.45 },
  surface: { default_isovalue: 0.25, min_positive: 0.25 }
};
const densityDefaultsOutput = {
  _ui2_ngl_density_user_isovalue: null,
  _ui2_ngl_density_user_opacity: null
};
assert.strictEqual(
  hooks.nglDensityOpacity(densityDefaultsOutput, densityDefaultsPayload),
  0.45,
  "UI2 treats a reset density opacity as absent and retains the producer default"
);
assert.deepStrictEqual(
  hooks.nglDensitySurfaceParams(densityDefaultsOutput, densityDefaultsPayload).isolevel,
  0.25,
  "UI2 treats a reset density contour as absent and retains the producer default"
);

const delayed = [];
const removed = [];
const slowViewer = { _ui2NglRenderRevision: 1, _ui2NglStage: {
  loadFile() { return new Promise(resolve => delayed.push(resolve)); },
  removeComponent(item) { removed.push(item); }
}};
const firstLoad = hooks.loadNglDensitySurface(slowViewer, {loadname:"slow.cube"});
const nextLoad = hooks.loadNglDensitySurface(slowViewer, {loadname:"next.cube"});
delayed[0]("earlier");
await firstLoad;
assert.deepStrictEqual(removed, ["earlier"], "superseded loads cannot replace a newer density request");
slowViewer._ui2NglRenderRevision++;
delayed[1]("abandoned");
await nextLoad;
assert.deepStrictEqual(removed, ["earlier", "abandoned"], "late loads cannot leak into another viewer");

let resolveStaleDensity;
const staleDensityComponent = {};
const staleDensityStage = {
  loadFile() {
    return new Promise((resolve) => { resolveStaleDensity = resolve; });
  },
  removeComponent(component) {
    this.removedComponent = component;
  }
};
const staleDensityOutput = {
  _ui2NglStage: staleDensityStage,
  _ui2NglRenderRevision: 30
};
const staleDensityLoad = hooks.loadNglDensitySurface(
  staleDensityOutput,
  Object.assign({ loadname: "results/density.cube", loadparams: { ext: "cube" } }, densityDefaultsPayload),
  30
);
staleDensityOutput._ui2NglStage = {};
staleDensityOutput._ui2NglRenderRevision = 31;
resolveStaleDensity(staleDensityComponent);
staleDensityLoad.then(() => {
  assert.strictEqual(
    staleDensityStage.removedComponent,
    staleDensityComponent,
    "UI2 discards a density component that finishes after its NGL stage was replaced"
  );
});

const coverageOutput = {
  _ui2NglViewerConfig: {
    stream_preview_coverage: { frame_field: "frame_id", label: "accepted structures" }
  },
  _ui2_ngl_frames: [{ frame_id: "200" }],
  _ui2_ngl_telemetry: { rendered_frames: 10 }
};
assert.strictEqual(
  hooks.ngl_stream_telemetry_label(coverageOutput),
  "Preview rendered 10 of 200 accepted structures (5%)",
  "UI2 displays a module-declared bounded-preview coverage percentage"
);

// Two views of a neutral cuboid, including reattachment from final JSON.
{
  const grids = [{ lower: [0,0,0], upper: [3,3,3], divisions: [3,3,3] },
                 { lower: [1,1,1], upper: [2,2,2], accent: true }];
  const payload = { spatialViews: [
    { label: "Interior", selection: "NONE", grids: [grids[1]] },
    { label: "Complete", selection: "*", grids }
  ] };
  const savedNgl = context.window.NGL;
  context.window.NGL = { Euler: class {}, Quaternion: class {setFromEuler() {return this;}}, Shape: class {
    constructor() { this.lines = []; }
    addCylinder(a,b) { this.lines.push([a,b]); }
  } };
  for (const input of [payload, JSON.parse(JSON.stringify(payload))]) {
    const controls = createNode("div");
    controls.prepend = group => controls.children.unshift(group);
    const output = { querySelector: s => s === ".ui2-ngl-buttons" ? controls : null };
    const stage = { viewerControls: {rotate() {}}, addComponentFromObject(shape) {return {shape,addRepresentation() {}};},
                    removeComponent(c) { c.removed = true; } };
    const component = { stage, setSelection(s) {this.selection = s;} };
    hooks.renderNglSpatialViews(output, component, input);
    assert.strictEqual(controls.children.length, 0);
    output._ui2NglViewerConfig = {capabilities:{spatial_views:true}};
    hooks.renderNglSpatialViews(output, component, input);
    assert.strictEqual(controls.children.length, 1);
    const [interior, complete] = controls.children[0].children;
    assert.strictEqual(component.selection, "NONE");
    const first = output._ui2NglOutline;
    assert.strictEqual(first.shape.lines.length, 12);
    complete.dispatchEvent({type:"click"});
    assert.strictEqual(component.selection, "*");
    assert.strictEqual(first.removed, true);
    assert.strictEqual(interior.getAttribute("aria-pressed"), "false");
    assert.strictEqual(complete.getAttribute("aria-pressed"), "true");
    const lines = output._ui2NglOutline.shape.lines;
    assert.strictEqual(lines.length, 48 + 12);
    assert(lines.some(pair => JSON.stringify(pair) === "[[1,1,0],[1,1,3]]"));
  }
  context.window.NGL = savedNgl;
}

const nglVisibilityCalls = [];
const nglVisibilityPlot = {
  hidden: false,
  offsetParent: null,
  getBoundingClientRect() {
    return { width: 0, height: 0 };
  }
};
const nglVisibilityOutput = {
  _ui2NglNeedsVisibleAutoView: true,
  _ui2NglStage: {
    handleResize() { nglVisibilityCalls.push("resize"); },
    viewer: { requestRender() { nglVisibilityCalls.push("render"); } }
  },
  _ui2NglComponent: {
    autoView() { nglVisibilityCalls.push("autoview"); }
  },
  querySelector(selector) {
    return selector === ".ui2-ngl-plot" ? nglVisibilityPlot : null;
  }
};
assert.strictEqual(
  hooks.resizeNglOutputWhenVisible(nglVisibilityOutput),
  false,
  "UI2 defers NGL fitting while a result tab has no visible geometry"
);
assert.deepStrictEqual(nglVisibilityCalls, [], "hidden NGL output does not fit against a zero-size stage");
nglVisibilityPlot.offsetParent = {};
nglVisibilityPlot.getBoundingClientRect = () => ({ width: 640, height: 480 });
assert.strictEqual(
  hooks.resizeNglOutputWhenVisible(nglVisibilityOutput),
  true,
  "UI2 fits NGL when the result tab first receives usable geometry"
);
assert.deepStrictEqual(
  nglVisibilityCalls,
  ["resize", "render", "autoview"],
  "first visible NGL fit resizes, renders, and centers the loaded structure"
);
hooks.resizeNglOutputWhenVisible(nglVisibilityOutput);
assert.deepStrictEqual(
  nglVisibilityCalls,
  ["resize", "render", "autoview", "resize", "render"],
  "later layout changes resize NGL without resetting the user's camera"
);

window.__styleVars = {
  "--ui2-panel": "#1a201f",
  "--ui2-bg": "#111615",
  "--ui2-text": "#eef4f1",
  "--ui2-border": "#33403d"
};
const producerPlotLayout = {
  width: 1200,
  height: 760,
  title: "Monomer Monte Carlo Progress",
  font: { size: 14 },
  margin: { l: 3, r: 4, t: 5, b: 6 },
  paper_bgcolor: "#ff0000",
  plot_bgcolor: "#00ff00"
};
const fittedPlotLayout = hooks.plotlyLayoutForOutput(
  { dataset: { plotFit: "pane" } },
  producerPlotLayout
);
assert.strictEqual(fittedPlotLayout.width, undefined, "MMC fit-to-pane removes producer Plotly width from the client copy");
assert.strictEqual(fittedPlotLayout.height, undefined, "MMC fit-to-pane removes producer Plotly height from the client copy");
assert.strictEqual(fittedPlotLayout.autosize, true, "MMC fit-to-pane keeps Plotly autosizing enabled");
assert.strictEqual(fittedPlotLayout.modebar.orientation, "h", "UI2 explicitly requires a horizontal Plotly modebar");
assert.strictEqual(JSON.stringify(fittedPlotLayout.margin), JSON.stringify({ l: 72, r: 32, t: 96, b: 128, autoexpand: true }), "UI2 reserves top and below-plot legend margins and permits Plotly to expand them");
assert.strictEqual(fittedPlotLayout.font.size, undefined, "UI2 does not inherit producer font sizing");
assert.strictEqual(fittedPlotLayout.paper_bgcolor, "#1a201f", "UI2 owns fitted Plotly surface color");
assert.strictEqual(fittedPlotLayout.plot_bgcolor, "#1a201f", "UI2 owns fitted Plotly plot color");
assert.strictEqual(producerPlotLayout.width, 1200, "MMC fit-to-pane does not mutate the producer Plotly width");
assert.strictEqual(producerPlotLayout.height, 760, "MMC fit-to-pane does not mutate the producer Plotly height");
const inheritedFitHost = {
  dataset: {},
  closest(selector) {
    return selector === "[data-plot-fit]" ? { dataset: { plotFit: "pane" } } : null;
  }
};
const inheritedFittedPlotLayout = hooks.plotlyLayoutForOutput(inheritedFitHost, producerPlotLayout);
assert.strictEqual(inheritedFittedPlotLayout.width, undefined, "dynamic MMC Plotly children inherit the pane-fit width rule");
assert.strictEqual(inheritedFittedPlotLayout.height, undefined, "dynamic MMC Plotly children inherit the pane-fit height rule");
const fixedPlotLayout = hooks.plotlyLayoutForOutput(
  { dataset: {} },
  producerPlotLayout
);
const producerLegendLayout = {
  legend: { x: 0.98, y: 1, xanchor: "right", yanchor: "top" },
  legend2: { x: 0.02, y: 0.35, xanchor: "left", yanchor: "top" }
};
const placedLegendLayout = hooks.plotlyLayoutForOutput({ dataset: {} }, producerLegendLayout);
assert.strictEqual(placedLegendLayout.legend.orientation, "h", "UI2 places the primary Plotly legend below the plot as a horizontal row");
assert.strictEqual(placedLegendLayout.legend.x, 0.5, "UI2 centers the primary Plotly legend below the plot");
assert.strictEqual(placedLegendLayout.legend.xref, "container", "UI2 centers legends against the complete Plotly container");
assert.strictEqual(placedLegendLayout.legend.yref, "container", "UI2 positions legends against the complete Plotly container");
assert.strictEqual(placedLegendLayout.legend.y, 0, "UI2 initially anchors the primary Plotly legend at the container bottom");
assert.strictEqual(placedLegendLayout.legend.yanchor, "bottom", "UI2 keeps wrapped legend rows above their container anchor");
assert.strictEqual(placedLegendLayout.margin.b, 184, "UI2 reserves bottom margin for every below-plot legend row");
const wrappedLegendOutput = {
  _fullLayout: { margin: { b: 128 }, legend: {} },
  clientHeight: 460,
  getBoundingClientRect() { return { height: 460 }; },
  querySelector(selector) {
    return selector === ".legend"
      ? { getBoundingClientRect() { return { height: 82 }; } }
      : null;
  }
};
const wrappedLegendUpdate = hooks.plotlyLegendFitUpdate(wrappedLegendOutput);
assert.strictEqual(wrappedLegendUpdate["legend.yref"], "container", "wrapped legends remain positioned relative to the complete container");
assert.strictEqual(wrappedLegendUpdate["legend.y"], 12 / 460, "wrapped legends retain bottom padding independent of their row count");
assert.strictEqual(wrappedLegendUpdate["margin.b"], 178, "UI2 reserves the measured wrapped-legend height plus the x-axis band and gaps");
const singleRowLegendUpdate = hooks.plotlyLegendFitUpdate({
  _fullLayout: { margin: { b: 240 }, legend: {} },
  clientHeight: 460,
  querySelector(selector) {
    return selector === ".legend"
      ? { getBoundingClientRect() { return { height: 30 }; } }
      : null;
  }
});
assert.strictEqual(singleRowLegendUpdate["margin.b"], 128, "a wider single-row legend releases margin retained from an earlier wrapped layout");
const noLegendUpdate = hooks.plotlyLegendFitUpdate({
  _fullLayout: { margin: { b: 128 }, legend: {} },
  clientHeight: 460,
  querySelector() { return null; }
});
assert.strictEqual(noLegendUpdate, null, "plots without a rendered legend keep their existing layout");
let legendRelayoutCalls = 0;
const readyLegendOutput = {
  isConnected: true,
  data: [{ x: [1], y: [2] }],
  _fullLayout: { margin: { b: 128 }, legend: {} },
  clientHeight: 460,
  getBoundingClientRect() { return { height: 460 }; },
  querySelector(selector) {
    return selector === ".legend"
      ? { getBoundingClientRect() { return { height: 30 }; } }
      : null;
  }
};
window.Plotly = {
  relayout(output, update) {
    legendRelayoutCalls += 1;
    return { output, update };
  },
  Plots: { resize() {} }
};
assert.strictEqual(hooks.plotlyOutputReadyForRelayout(readyLegendOutput), true, "a connected rendered Plotly output is ready for legend relayout");
hooks.fitPlotlyLegendsBelowPlot(readyLegendOutput);
assert.strictEqual(legendRelayoutCalls, 1, "an active rendered Plotly output still receives legend relayout");
assert.strictEqual(hooks.fitPlotlyLegendsBelowPlot({ ...readyLegendOutput, isConnected: false }), null, "a detached Plotly output skips stale legend relayout");
assert.strictEqual(hooks.fitPlotlyLegendsBelowPlot({ ...readyLegendOutput, _fullLayout: undefined }), null, "a purged Plotly output skips stale legend relayout");
assert.strictEqual(legendRelayoutCalls, 1, "stale Plotly outputs never call Plotly.relayout");
window.Plotly.relayout = () => { throw new Error("active relayout failure"); };
assert.throws(() => hooks.fitPlotlyLegendsBelowPlot(readyLegendOutput), /active relayout failure/, "unexpected active Plotly relayout errors remain visible");
window.Plotly.relayout = () => { legendRelayoutCalls += 1; };
const purgedDuringResize = { ...readyLegendOutput };
window.Plotly.Plots.resize = () => ({
  then(callback) {
    purgedDuringResize._fullLayout = undefined;
    callback();
  }
});
hooks.resizePlotlyOutputToVisibleBox(purgedDuringResize, { width: 640, height: 460 });
assert.strictEqual(legendRelayoutCalls, 1, "a plot purged while resize resolves skips the delayed legend relayout");
hooks.setPlotBackgroundModePreference("contrast_canvas", true);
const contrastingPlotLayout = hooks.plotlyLayoutForOutput({ dataset: {} }, producerPlotLayout);
assert.strictEqual(contrastingPlotLayout.paper_bgcolor, "#f7f8f6", "UI2 resolves a contrasting light canvas from a dark panel");
const contrastSourceSnapshot = JSON.stringify(producerPlotLayout);
contrastingPlotLayout.xaxis = { title: "Distance", tickfont: { size: 11 } };
contrastingPlotLayout.legend = { font: { size: 12 } };
contrastingPlotLayout.hoverlabel = { font: { size: 10 } };
contrastingPlotLayout.annotations = [{ text: "Summary" }];
hooks.applyPlotlyTheme(contrastingPlotLayout);
assert.strictEqual(contrastingPlotLayout.font.color, "#17201d", "light final paper uses dark figure text even under a dark UI theme");
assert.strictEqual(contrastingPlotLayout.xaxis.color, "#17201d", "light final plot uses dark axis text");
assert.strictEqual(contrastingPlotLayout.xaxis.title.font.color, "#17201d", "axis titles follow final plot luminance");
assert.strictEqual(contrastingPlotLayout.xaxis.tickfont.color, "#17201d", "axis ticks follow final plot luminance without losing their size");
assert.strictEqual(contrastingPlotLayout.xaxis.tickfont.size, 11, "surface contrast preserves authored axis font sizing");
assert.strictEqual(contrastingPlotLayout.legend.font.color, "#17201d", "legend text follows its final translucent light surface");
assert.deepStrictEqual(contrastingPlotLayout.hoverlabel, { font: { size: 10 } }, "surface policy leaves hover colors to Plotly while preserving authored sizing");
assert.strictEqual(contrastingPlotLayout.annotations[0].font.color, "#17201d", "annotation text follows the final paper surface");
assert.strictEqual(contrastingPlotLayout.modebar.color, "#17201d", "modebar controls follow final paper luminance");
assert.strictEqual(JSON.stringify(producerPlotLayout), contrastSourceSnapshot, "surface contrast never mutates producer layout data");
const darkCanvasLayout = { paper_bgcolor: "#202725", plot_bgcolor: "#202725", title: "Dark", xaxis: {}, yaxis: {}, legend: {} };
hooks.applyPlotlyTheme(darkCanvasLayout);
assert.strictEqual(darkCanvasLayout.font.color, "#eef4f1", "dark final paper uses light figure text even under a light surrounding theme");
assert.strictEqual(darkCanvasLayout.xaxis.gridcolor, "rgba(238, 244, 241, 0.16)", "dark final plot uses a visible light grid");
assert.strictEqual(darkCanvasLayout.legend.font.color, "#eef4f1", "dark final legend uses light text");
// Neutral opposite-surface legends must resolve headings from their own surface.
for (const [paper, background, expected] of [
  ["#202725", "#ffffff", "#17201d"],
  ["#ffffff", "#202725", "#eef4f1"]
]) {
  const saved = { paper_bgcolor: paper,
    legend: { bgcolor: background, font: { size: 12 }, grouptitlefont: { size: 13, family: "serif" } },
    legend2: { bgcolor: background, grouptitlefont: { color: "#ff0000", size: 15 } } };
  const snapshot = JSON.stringify(saved);
  const display = JSON.parse(snapshot);
  hooks.applyPlotlyTheme(display);
  for (const key of ["legend", "legend2"]) {
    assert.strictEqual(display[key].grouptitlefont.color, expected, "group headings follow their legend surface");
    assert.strictEqual(display[key].font.color, expected, "ordinary legend entries keep resolved contrast");
  }
  assert.strictEqual(display.legend.grouptitlefont.size, 13, "heading size is preserved");
  assert.strictEqual(display.legend.grouptitlefont.family, "serif", "heading family is preserved");
  assert.strictEqual(display.legend2.grouptitlefont.size, 15, "numbered legend heading size is preserved");
  const restored = JSON.parse(snapshot);
  hooks.applyPlotlyTheme(restored);
  assert.strictEqual(JSON.stringify(restored), JSON.stringify(display), "saved-output reconstruction restores heading contrast");
  const styled = JSON.stringify(display);
  hooks.applyPlotlyTheme(display);
  assert.strictEqual(JSON.stringify(display), styled, "heading contrast is idempotent");
  assert.strictEqual(JSON.stringify(saved), snapshot, "saved layout remains immutable");
}
assert.strictEqual(contrastingPlotLayout.legend.grouptitlefont.color, contrastingPlotLayout.legend.font.color, "ordinary light legend heading shares entry contrast");
assert.strictEqual(darkCanvasLayout.legend.grouptitlefont.color, darkCanvasLayout.legend.font.color, "ordinary dark legend heading shares entry contrast");
hooks.setPlotBackgroundModePreference("match_panel", true);
assert.strictEqual(fixedPlotLayout.width, undefined, "ordinary UI2 Plotly outputs remove producer width");
assert.strictEqual(fixedPlotLayout.height, undefined, "ordinary UI2 Plotly outputs remove producer height");
const centralizedPlotConfig = hooks.plotlyConfigForOutput({
  config: {
    responsive: false,
    displaylogo: true,
    modeBarButtonsToAdd: ["drawline"],
    genapp_chart_editor: { enabled: true, url: "_cedit/_chart_edit.html" }
  }
});
assert.strictEqual(centralizedPlotConfig.responsive, true, "UI2 owns Plotly responsive behavior");
assert.strictEqual(centralizedPlotConfig.scrollZoom, true, "UI2 keeps Plotly scroll-wheel zoom");
assert.strictEqual(centralizedPlotConfig.displaylogo, false, "UI2 owns Plotly branding behavior");
assert.strictEqual(JSON.stringify(centralizedPlotConfig.toImageButtonOptions), JSON.stringify({ format: "png", scale: 2 }), "UI2 restores scale-2 PNG export");
assert.strictEqual(JSON.stringify(centralizedPlotConfig.modeBarButtonsToRemove), JSON.stringify(["select2d", "lasso2d", "sendDataToCloud", "editInChartStudio"]), "UI2 removes selection and retired cloud controls");
assert.strictEqual(JSON.stringify(centralizedPlotConfig.modeBarButtonsToAdd), JSON.stringify(["togglespikelines", "v1hovermode", "hovercompare"]), "UI2 restores compatible hover and spike controls without producer toolbar policy");
assert.strictEqual(centralizedPlotConfig.genapp_chart_editor.enabled, true, "UI2 preserves explicit Chart Editor availability metadata");
const nonOptedInPlotConfig = hooks.plotlyConfigForOutput({ data: [], layout: {} });
assert.strictEqual(nonOptedInPlotConfig.genapp_chart_editor, undefined, "UI2 leaves non-opted-in application plots without the Chart Editor");
window.GenAppUi2App.directives = {
  ui2_plotly_chart_editor: "true",
  ui2_plotly_chart_editor_url: "_cedit/_chart_edit.html",
  ui2_plotly_chart_editor_target: "_blank"
};
const applicationEditorConfig = hooks.plotlyConfigForOutput({ data: [], layout: {} });
assert.strictEqual(applicationEditorConfig.genapp_chart_editor.enabled, true, "UI2 applies the application Chart Editor default to an ordinary figure");
assert.strictEqual(applicationEditorConfig.genapp_chart_editor.url, "_cedit/_chart_edit.html", "UI2 applies the application Chart Editor URL");
const explicitlyDisabledEditorConfig = hooks.plotlyConfigForOutput({
  config: { genapp_chart_editor: { enabled: false } }
});
assert.strictEqual(explicitlyDisabledEditorConfig.genapp_chart_editor, undefined, "an explicit figure declaration can disable the application Chart Editor default");
const explicitEditorOverrideConfig = hooks.plotlyConfigForOutput({
  config: { genapp_chart_editor: { enabled: true, url: "edit/override.html", target: "plot-editor" } }
});
assert.strictEqual(explicitEditorOverrideConfig.genapp_chart_editor.url, "edit/override.html", "an explicit figure declaration can override the application Chart Editor URL");
window.Plotly = { Icons: { pencil: {} } };
const handoffFigure = { data: [{ x: [1], y: [2] }], layout: { title: "Source" } };
const handoffConfig = hooks.plotlyConfigForOutput(handoffFigure);
hooks.applyPlotlyModebarHooks(handoffFigure, handoffConfig);
hooks.applyPlotlyModebarHooks(handoffFigure, handoffConfig);
assert.strictEqual(handoffConfig.modeBarButtonsToAdd.length, 4, "repeated UI2 rendering keeps the three standard additions and does not duplicate the Chart Editor button");
const modebarOutput = createNode("div");
const modebar = createNode("div");
modebar.className = "modebar vertical";
modebarOutput.appendChild(modebar);
const modebarButton = createNode("a");
modebarButton.className = "modebar-btn";
modebarButton.setAttribute("data-title", "Edit in Chart Editor");
const modebarListeners = {};
modebarButton.addEventListener = (type, listener) => {
  modebarListeners[type] = listener;
};
const modebarDispatchedEvents = [];
modebarButton.dispatchEvent = (event) => {
  modebarDispatchedEvents.push(event);
  return true;
};
let modebarScrollOptions = null;
modebarButton.scrollIntoView = (options) => {
  modebarScrollOptions = options;
};
modebar.appendChild(modebarButton);
assert.strictEqual(hooks.normalizePlotlyModebar(modebarOutput), modebar, "UI2 finds the rendered Plotly modebar");
hooks.normalizePlotlyModebar(modebarOutput);
assert.strictEqual(modebar.classList.contains("vertical"), false, "UI2 removes Plotly vertical modebar state on every render");
assert.strictEqual(modebar.classList.contains("ui2-modebar-horizontal"), true, "UI2 marks the rendered modebar with its horizontal layout contract");
assert.strictEqual(modebar.getAttribute("role"), "group", "UI2 identifies the scrollable modebar as one control group");
assert.strictEqual(modebar.getAttribute("tabindex"), "0", "UI2 makes the horizontal modebar itself keyboard-scrollable");
hooks.improvePlotlyModebarAccessibility(modebarOutput);
assert.strictEqual(modebarButton.getAttribute("role"), "button", "UI2 gives Plotly modebar controls button semantics");
assert.strictEqual(modebarButton.getAttribute("tabindex"), "0", "UI2 makes Plotly modebar controls keyboard reachable");
assert.strictEqual(modebarButton.getAttribute("aria-label"), "Edit in Chart Editor", "UI2 exposes the Plotly modebar tooltip as an accessible name");
assert.strictEqual(modebarButton.getAttribute("title"), "Edit in Chart Editor", "UI2 supplies an unclipped native mouse-hover tooltip");
let modebarKeyboardPrevented = 0;
let modebarKeyboardStopped = 0;
const modebarKeyboardEvent = (key) => ({
  key,
  preventDefault() { modebarKeyboardPrevented += 1; },
  stopPropagation() { modebarKeyboardStopped += 1; }
});
modebarListeners.keydown(modebarKeyboardEvent("Enter"));
modebarListeners.keydown(modebarKeyboardEvent(" "));
modebarListeners.keydown(modebarKeyboardEvent("ArrowRight"));
assert.strictEqual(modebarKeyboardPrevented, 2, "UI2 reserves Enter and Space for the focused Plotly control");
assert.strictEqual(modebarKeyboardStopped, 2, "UI2 keeps Plotly control activation from leaking into plot keyboard handling");
assert.strictEqual(modebarDispatchedEvents.length, 2, "Enter and Space each dispatch one real click event to the Plotly control");
assert.strictEqual(modebarDispatchedEvents.every((event) => event.type === "click" && event.bubbles), true, "UI2 sends bubbling click events through Plotly's installed listeners");
modebarListeners.focus();
assert.strictEqual(
  JSON.stringify(modebarScrollOptions),
  JSON.stringify({ block: "nearest", inline: "nearest" }),
  "keyboard focus scrolls each Plotly control into the visible toolbar lane"
);
const displayedFigure = {
  data: [{ x: [3, 4], y: [5, 6], name: "displayed" }],
  layout: { title: "Displayed", width: 900, height: 600 }
};
await handoffConfig.modeBarButtonsToAdd.find((button) => button?.name === "editInChartEditor").click(displayedFigure);
const handoffKey = Object.keys(window.__localStorage).find((key) => key.startsWith("gace_"));
assert.ok(handoffKey, "Chart Editor stores the handoff snapshot before the click handler finishes");
const handoffSnapshot = JSON.parse(window.__localStorage[handoffKey]);
assert.strictEqual(JSON.stringify(handoffSnapshot.data), JSON.stringify(displayedFigure.data), "Chart Editor handoff preserves the displayed trace data");
assert.strictEqual(handoffSnapshot.layout.title, "Displayed", "Chart Editor handoff preserves the displayed layout");
assert.strictEqual(handoffSnapshot.layout.width, undefined, "Chart Editor handoff removes responsive display width");
assert.strictEqual(handoffSnapshot.layout.height, undefined, "Chart Editor handoff removes responsive display height");
assert.strictEqual(handoffSnapshot.layout.autosize, true, "Chart Editor handoff restores editor autosizing");
assert.strictEqual(window.__openCalls.length, 1, "Chart Editor handoff opens one editor window");
assert.strictEqual(window.__openCalls[0].target, "_blank", "Chart Editor handoff uses the application target");
assert.strictEqual(window.__openCalls[0].features, "noopener", "Chart Editor handoff isolates the new window opener");
assert.strictEqual(new URL(window.__openCalls[0].url).pathname, "/sassie3/_cedit/_chart_edit.html", "Chart Editor handoff resolves the application-local editor URL");
assert.strictEqual(new URL(window.__openCalls[0].url).searchParams.get("id"), handoffKey, "Chart Editor handoff supplies the one-shot snapshot id");
const multiAxisLayout = { xaxis4: {}, yaxis4: {} };
hooks.applyPlotlyTheme(multiAxisLayout);
assert.strictEqual(multiAxisLayout.xaxis4.gridcolor, "rgba(238, 244, 241, 0.16)", "UI2 themes fourth-and-later x axes from the final plot surface");
assert.strictEqual(multiAxisLayout.yaxis4.gridcolor, "rgba(238, 244, 241, 0.16)", "UI2 themes fourth-and-later y axes from the final plot surface");
const neutralSeries = [
  { name: "sample 00001", meta: { series_role: "replicate" }, x: [0.01], y: [1.0] },
  { name: "reference", meta: { series_role: "reference" }, x: [0.01], y: [1.1] }
];
const neutralPresentationHost = { dataset: { plotPresentation: JSON.stringify({ traceRoles: { replicate: { token: "context", legend: "hide" } } }) } };
const neutralPresentationOutput = { closest: () => neutralPresentationHost };
const renderedNeutralSeries = hooks.plotlyDataForOutput(neutralPresentationOutput, neutralSeries);
assert.strictEqual(renderedNeutralSeries[0].showlegend, false, "an opted-in neutral context series can be hidden from the legend");
assert.strictEqual(renderedNeutralSeries[0].line.color, "rgba(113, 196, 232, 0.42)", "UI2 gives a neutral context token a consistent translucent line");
assert.strictEqual(renderedNeutralSeries[1].showlegend, undefined, "a role without view presentation remains unchanged");
assert.strictEqual(neutralSeries[0].showlegend, undefined, "UI2 does not mutate the saved scientific figure");
assert.strictEqual(neutralSeries[0].line, undefined, "UI2 does not put visual policy into the saved scientific figure");
window.GENAPP_PLOT_PRESENTATIONS = {
  house: {
    font: { family: "Artist Sans", title_size: 19, label_size: 13, tick_size: 11 },
    background: { page: "#fdfcf8", plot: "#ffffff" },
    grid: { appearance: "subtle", width: 2 },
    legend: { background: "translucent", border: "subtle", font_size: 10 },
    palette: { primary: "#204a87" },
    palette_variants: { dark_surface: { primary: "#f5c542" } },
    styles: { focal: { color: "primary", line_width: 4, marker: "diamond", marker_size: 8 } }
  },
  accent: {
    inherits: "house",
    styles: { focal: { color: "#a51d2d", line_width: 5 } }
  }
};
const catalogPresentationHost = { dataset: { plotPresentation: JSON.stringify({ profile: "accent", traceRoles: { replicate: { token: "focal" } } }) } };
const catalogPresentationOutput = { closest: () => catalogPresentationHost };
const catalogSeries = hooks.plotlyDataForOutput(catalogPresentationOutput, neutralSeries);
assert.strictEqual(catalogSeries[0].line.color, "#a51d2d", "an opted-in profile overrides a house token color");
assert.strictEqual(catalogSeries[0].line.width, 5, "an opted-in profile overrides a house token width");
assert.strictEqual(catalogSeries[0].marker.symbol, "diamond", "a profile inherits the house marker style");
assert.strictEqual(catalogSeries[0].marker.size, 8, "a profile inherits the house marker size");
const housePresentationHost = { dataset: { plotPresentation: JSON.stringify({ profile: "house", traceRoles: { replicate: { token: "focal" } } }) } };
const housePresentationOutput = { closest: () => housePresentationHost };
const darkSurfaceSeries = hooks.plotlyDataForOutput(
  housePresentationOutput, neutralSeries,
  { plot_bgcolor: "#202725", paper_bgcolor: "#202725" });
assert.strictEqual(darkSurfaceSeries[0].line.color, "#f5c542",
  "UI2 resolves trace palette tokens after the final plot surface is known");
const catalogLayout = hooks.plotlyLayoutForOutput(catalogPresentationOutput, { title: "Neutral figure", xaxis: { title: "x" }, yaxis: { title: "y" } });
assert.strictEqual(catalogLayout.paper_bgcolor, "#fdfcf8", "a presentation profile controls its plot surface without producer geometry");
assert.strictEqual(catalogLayout.font.family, "Artist Sans", "a presentation profile controls its font family");
assert.strictEqual(catalogLayout.xaxis.gridwidth, 2, "a presentation profile controls grid thickness");
assert.strictEqual(catalogLayout.xaxis.title.font.size, 13, "a presentation profile controls axis label size");
const unoptedLayout = hooks.plotlyLayoutForOutput({ dataset: {}, closest: () => null }, { xaxis: {} });
assert.strictEqual(unoptedLayout.paper_bgcolor, "#1a201f", "a non-opted-in plot retains the UI2 theme surface");
const layoutPolicy = window.GenAppPlotlyLayout;
const measureAxisTitle = (text) => String(text).length * 10;
assert.strictEqual(
  layoutPolicy.wrapPlainText("New cells / accepted structure", 400, measureAxisTitle),
  "New cells / accepted structure",
  "a wide axis retains its plain semantic title"
);
assert.strictEqual(
  layoutPolicy.wrapPlainText("New cells / accepted structure", 190, measureAxisTitle),
  "New cells /<br>accepted structure",
  "a narrower axis wraps at the approved separator and a word boundary"
);
assert.strictEqual(
  layoutPolicy.wrapPlainText("New cells / accepted structure", 120, measureAxisTitle),
  "New cells /<br>accepted<br>structure",
  "an axis title uses as many complete-word lines as its rendered span requires"
);
assert.strictEqual(
  layoutPolicy.wrapPlainText("Energy <sup>2</sup>", 80, measureAxisTitle),
  "Energy <sup>2</sup>",
  "automatic wrapping leaves explicitly marked-up titles unchanged"
);
const neutralWrapPlot = {
  _fullLayout: { yaxis2: { _length: 128, title: { font: { size: 13 } } } },
  layout: { yaxis2: { title: { text: "Observed samples / retained observation" } } }
};
const neutralSourceLayout = {
  yaxis2: { title: "Observed samples / retained observation" }
};
const neutralWrapUpdate = layoutPolicy.axisTitleWrapUpdate(
  neutralWrapPlot,
  neutralSourceLayout,
  { axisTitleOverflow: "wrap" },
  { measureText: measureAxisTitle }
);
assert.ok(neutralWrapUpdate["yaxis2.title.text"].includes("<br>"), "a neutral opted-in subplot receives a responsive title update");
assert.strictEqual(neutralWrapUpdate["yaxis2.automargin"], true, "a wrapped title receives generic automatic margin fitting");
assert.strictEqual(
  layoutPolicy.axisTitleWrapUpdate(neutralWrapPlot, neutralSourceLayout, {}, { measureText: measureAxisTitle }),
  null,
  "a non-opted-in subplot remains unchanged"
);
neutralWrapPlot._fullLayout.yaxis2._length = 520;
neutralWrapPlot.layout.yaxis2.title.text = neutralWrapUpdate["yaxis2.title.text"];
assert.strictEqual(
  layoutPolicy.axisTitleWrapUpdate(
    neutralWrapPlot,
    neutralSourceLayout,
    { axisTitleOverflow: "wrap" },
    { measureText: measureAxisTitle }
  )["yaxis2.title.text"],
  "Observed samples / retained observation",
  "expanding a subplot restores the original unwrapped title"
);
assert.strictEqual(
  neutralSourceLayout.yaxis2.title,
  "Observed samples / retained observation",
  "responsive title fitting never mutates the saved source layout"
);
const bareAnnotationLayout = {
  xaxis: { range: [0, 0.003], autorange: false },
  yaxis: { range: [-5, -2] },
  annotations: [
    { name: "summary_note", text: "Summary" },
    { name: "method_note", text: "Method", xref: "x", x: 4, showarrow: true },
    { name: "inside_note", text: "Inside", xref: "x", x: 0.002, showarrow: true },
    { text: "Unnamed", x: 0.001 }
  ]
};
const bareAnnotationBefore = JSON.stringify(bareAnnotationLayout);
const bareAnnotationSelection = { annotationPlacement: { summary_note: "above_plot", method_note: "above_plot" } };
const preparedAnnotations = layoutPolicy.prepareAnnotationPlacement(bareAnnotationLayout, bareAnnotationSelection);
for (const annotation of preparedAnnotations.annotations.slice(0, 2)) {
  assert.strictEqual(annotation.xref, "paper");
  assert.strictEqual(annotation.yref, "paper");
  assert.strictEqual(annotation.x, 0);
  assert.strictEqual(annotation.y, 1);
  assert.strictEqual(annotation.xanchor, "left");
  assert.strictEqual(annotation.yanchor, "bottom");
  assert.strictEqual(annotation.showarrow, false);
}
assert.strictEqual(JSON.stringify(bareAnnotationLayout), bareAnnotationBefore, "preparation preserves saved output");
assert.strictEqual(preparedAnnotations.annotations[2], bareAnnotationLayout.annotations[2], "unselected annotation is unchanged");
assert.strictEqual(preparedAnnotations.annotations[3], bareAnnotationLayout.annotations[3], "unnamed annotation is unchanged");
assert.strictEqual(preparedAnnotations.xaxis, bareAnnotationLayout.xaxis, "explicit scientific range is unchanged");
assert.strictEqual(preparedAnnotations.yaxis, bareAnnotationLayout.yaxis);
assert.strictEqual(layoutPolicy.prepareAnnotationPlacement(bareAnnotationLayout, {}), bareAnnotationLayout, "no opt-in is a no-op");
const emptyAnnotationLayout = { annotations: [] };
assert.strictEqual(layoutPolicy.prepareAnnotationPlacement(emptyAnnotationLayout, bareAnnotationSelection), emptyAnnotationLayout);
assert.strictEqual(JSON.stringify(layoutPolicy.prepareAnnotationPlacement(preparedAnnotations, bareAnnotationSelection)), JSON.stringify(preparedAnnotations), "preparation is stable across updates");
const preparedOutput = hooks.plotlyLayoutForOutput({
  dataset: {},
  closest() { return { dataset: { plotPresentation: JSON.stringify(bareAnnotationSelection) } }; }
}, bareAnnotationLayout);
assert.strictEqual(preparedOutput.annotations[0].xref, "paper", "the layout passed to newPlot/react is prepared");
assert.strictEqual(preparedOutput.annotations[0].showarrow, false);
const neutralAnnotationNodes = [48, 30].map((height) => ({
  getBoundingClientRect() { return { height }; }
}));
const neutralAnnotationPlot = {
  _fullLayout: { margin: { t: 96 } },
  layout: { margin: { t: 96 } },
  querySelectorAll(selector) {
    return selector === ".annotation" ? neutralAnnotationNodes : [];
  },
  querySelector(selector) {
    if (selector === ".gtitle") return { getBoundingClientRect() { return { height: 20 }; } };
    if (selector === ".modebar") return { getBoundingClientRect() { return { height: 24 }; } };
    return null;
  }
};
const neutralAnnotationLayout = {
  annotations: [
    { name: "summary_note", text: "Summary", xref: "paper", yref: "paper", y: 1.18 },
    { name: "method_note", text: "Method", xref: "paper", yref: "paper", y: 1.12 },
    { name: "inside_note", text: "Inside", xref: "paper", yref: "paper", y: 0.5 }
  ]
};
const neutralAnnotationUpdate = layoutPolicy.annotationPlacementUpdate(
  neutralAnnotationPlot,
  neutralAnnotationLayout,
  { annotationPlacement: { summary_note: "above_plot", method_note: "above_plot" } },
  { baseTopMargin: 96 }
);
assert.strictEqual(neutralAnnotationUpdate["annotations[0].xref"], "paper");
assert.strictEqual(neutralAnnotationUpdate["annotations[0].x"], 0);
assert.strictEqual(neutralAnnotationUpdate["annotations[0].xanchor"], "left");
assert.strictEqual(neutralAnnotationUpdate["annotations[0].showarrow"], false);
assert.strictEqual(neutralAnnotationUpdate["annotations[0].y"], 1, "the first opted-in annotation is anchored directly above the plotting area");
assert.strictEqual(neutralAnnotationUpdate["annotations[0].yshift"], 0, "the first annotation starts the responsive top lane");
assert.strictEqual(neutralAnnotationUpdate["annotations[1].yshift"], 60, "additional annotations stack by measured height and the shared gap");
assert.strictEqual(neutralAnnotationUpdate["margin.t"], 198, "the renderer reserves measured space above the plot");
assert.strictEqual(neutralAnnotationUpdate["annotations[2].y"], undefined, "an unselected in-plot annotation is unchanged");
assert.strictEqual(neutralAnnotationLayout.annotations[0].y, 1.18, "annotation fitting never mutates the saved source layout");
let settlingAnnotationHeight = 24;
const settlingAnnotationPlot = {
  _fullLayout: { margin: { t: 132 } },
  querySelectorAll(selector) {
    return selector === ".annotation"
      ? [{ getBoundingClientRect() { return { height: settlingAnnotationHeight }; } }]
      : [];
  },
  querySelector() { return null; }
};
const preWrapAnnotationUpdate = layoutPolicy.annotationPlacementUpdate(
  settlingAnnotationPlot,
  neutralAnnotationLayout,
  { annotationPlacement: { summary_note: "above_plot" } },
  { baseTopMargin: 96 }
);
assert.strictEqual(preWrapAnnotationUpdate["margin.t"], 132, "the first annotation pass uses its initial rendered height");
settlingAnnotationHeight = 96;
const settledAnnotationUpdate = layoutPolicy.annotationPlacementUpdate(
  settlingAnnotationPlot,
  neutralAnnotationLayout,
  { annotationPlacement: { summary_note: "above_plot" } },
  { baseTopMargin: 96 }
);
assert.strictEqual(settledAnnotationUpdate["margin.t"], 204, "the settled annotation pass reserves the post-wrap rendered height");
assert.strictEqual(
  layoutPolicy.annotationPlacementUpdate(neutralAnnotationPlot, neutralAnnotationLayout, {}, { baseTopMargin: 96 }),
  null,
  "a non-opted-in figure retains its declared annotation geometry"
);
assert.strictEqual(
  hooks.normalizeJobEvent({ version: 2, run: "run-1", module: "mmc", sequence: 1, channel: "log", topic: "run" }),
  null,
  "job event normalizer rejects unknown protocol versions"
);
const eventStore = hooks.createJobEventStore();
eventStore.reset("run-1", "monomer_monte_carlo");
let eventNotifications = 0;
const unsubscribeEvents = eventStore.subscribe(() => { eventNotifications += 1; });
const logEvent = {
  version: 1,
  run: "run-1",
  module: "monomer_monte_carlo",
  sequence: 1,
  timestamp: "2026-07-10T12:00:00Z",
  channel: "log",
  topic: "run",
  operation: "append",
  payload: { text: "first line\\n" }
};
assert.strictEqual(eventStore.apply(logEvent), true, "job event store accepts a valid event");
assert.strictEqual(eventStore.apply(logEvent), false, "job event store suppresses duplicate sequence numbers");
assert.strictEqual(eventStore.apply(Object.assign({}, logEvent, {
  sequence: 3,
  channel: "progress",
  operation: "snapshot",
  payload: { fraction: 0.3 }
})), true, "job event store accepts a later topic snapshot");
assert.strictEqual(JSON.stringify(eventStore.snapshot().missingSequences), "[2]", "job event store records a delivery gap");
assert.strictEqual(eventStore.apply(Object.assign({}, logEvent, {
  sequence: 2,
  payload: { text: "second line\\n" }
})), true, "job event store accepts a recovered missing event");
assert.strictEqual(JSON.stringify(eventStore.snapshot().missingSequences), "[]", "job event store clears a recovered sequence gap");
assert.strictEqual(
  JSON.stringify(eventStore.snapshot().channels.log.run.items.map((item) => item.text)),
  JSON.stringify(["first line\\n", "second line\\n"]),
  "job event store keeps append payloads in sequence recovery order"
);
const boundedJournalStore = hooks.createJobEventStore();
boundedJournalStore.reset("run-journal", "torsion_angle_monte_carlo");
const boundedJournalEvents = [
  {
    version: 1,
    run: "run-journal",
    module: "torsion_angle_monte_carlo",
    sequence: 401,
    timestamp: "2026-08-13T18:30:00Z",
    channel: "plot",
    topic: "plotout4",
    operation: "snapshot",
    payload: { figure: { data: [] } }
  },
  {
    version: 1,
    run: "run-journal",
    module: "torsion_angle_monte_carlo",
    sequence: 402,
    timestamp: "2026-08-13T18:30:01Z",
    channel: "progress",
    topic: "run",
    operation: "replace",
    payload: { fraction: 0.4 }
  }
];
assert.strictEqual(
  boundedJournalStore.applyMany(boundedJournalEvents, { allowJournalRecovery: true }).accepted,
  true,
  "a bounded journal can establish a live job baseline after its prefix expires"
);
assert.strictEqual(
  boundedJournalStore.snapshot().lastSequence,
  402,
  "journal recovery continues from its current contiguous range"
);
const laggedJournalStore = hooks.createJobEventStore();
laggedJournalStore.reset("run-journal", "torsion_angle_monte_carlo");
laggedJournalStore.apply(Object.assign({}, boundedJournalEvents[0], {
  sequence: 1,
  channel: "progress",
  topic: "run",
  payload: { fraction: 0.01 }
}));
const laggedRecovery = laggedJournalStore.applyMany(
  boundedJournalEvents,
  { allowJournalRecovery: true }
);
assert.strictEqual(
  JSON.stringify(laggedRecovery.applied.map((event) => event.sequence)),
  "[401,402]",
  "an authoritative journal bridges a sequence range evicted after the browser connected"
);
assert.strictEqual(
  JSON.stringify(laggedJournalStore.snapshot().missingSequences),
  "[]",
  "journal recovery clears sequence gaps that can no longer be delivered"
);
const anchorTailStore = hooks.createJobEventStore();
anchorTailStore.reset("run-anchor", "torsion_angle_monte_carlo");
const anchorTailRecovery = anchorTailStore.applyMany([
  Object.assign({}, boundedJournalEvents[0], { run: "run-anchor", sequence: 3 }),
  Object.assign({}, boundedJournalEvents[0], {
    run: "run-anchor",
    sequence: 401,
    operation: "append",
    payload: { traces: [{ index: 0, x: [10], y: [20] }] }
  })
], { allowJournalRecovery: true });
assert.strictEqual(
  JSON.stringify(anchorTailRecovery.applied.map((event) => event.sequence)),
  "[3,401]",
  "a retained plot snapshot is applied before the newest retained append tail"
);
const strictLiveStore = hooks.createJobEventStore();
strictLiveStore.reset("run-live", "torsion_angle_monte_carlo");
strictLiveStore.applyMany([Object.assign({}, boundedJournalEvents[0], {
  run: "run-live",
  sequence: 401
})]);
assert.strictEqual(
  strictLiveStore.snapshot().lastSequence,
  0,
  "an individual late live event remains pending until its missing prefix arrives"
);
eventStore.appendLegacyLog("legacy line\\n", "run-1", "monomer_monte_carlo");
assert.strictEqual(eventStore.snapshot().channels.log.run.value, "legacy line\\n", "legacy text adapter writes only to the run-log topic");
unsubscribeEvents();
assert(eventNotifications >= 4, "job event subscribers receive immutable state updates");
const terminalFailureStore = hooks.createJobEventStore();
terminalFailureStore.reset("run-failed", "neutral_module");
terminalFailureStore.apply({
  version: 1,
  run: "run-failed",
  module: "neutral_module",
  sequence: 1,
  timestamp: "2026-09-03T19:00:00Z",
  channel: "lifecycle",
  topic: "run",
  operation: "complete",
  payload: { state: "failed", message: "Expected analysis refusal" }
});
assert.strictEqual(
  terminalFailureStore.setLifecycle({ state: "complete" }, { source: "legacy" }),
  false,
  "legacy command completion does not replace a structured terminal failure"
);
assert.strictEqual(
  terminalFailureStore.snapshot().lifecycle.state,
  "failed",
  "structured failed lifecycle remains authoritative after command completion"
);
const terminalCancelledStore = hooks.createJobEventStore();
terminalCancelledStore.reset("run-cancelled", "neutral_module");
terminalCancelledStore.apply({
  version: 1,
  run: "run-cancelled",
  module: "neutral_module",
  sequence: 1,
  timestamp: "2026-09-03T19:01:00Z",
  channel: "lifecycle",
  topic: "run",
  operation: "complete",
  payload: { state: "cancelled" }
});
terminalCancelledStore.setLifecycle(
  { state: "complete" }, { source: "legacy" });
assert.strictEqual(
  terminalCancelledStore.snapshot().lifecycle.state,
  "cancelled",
  "structured cancellation remains authoritative after command completion"
);
const legacyLifecycleStore = hooks.createJobEventStore();
legacyLifecycleStore.reset("run-legacy", "neutral_module");
assert.strictEqual(
  legacyLifecycleStore.setLifecycle({ state: "complete" }, { source: "legacy" }),
  true,
  "legacy-only jobs continue to accept command completion status"
);
assert.strictEqual(
  legacyLifecycleStore.snapshot().lifecycle.state,
  "complete",
  "legacy-only completion remains visible without structured lifecycle events"
);
assert.strictEqual(
  terminalFailureStore.setLifecycle(
    { state: "failed", error: "Saved outputs are unavailable" },
    { source: "legacy" }
  ),
  true,
  "a later legacy result-access failure remains authoritative"
);
const transientEventStore = hooks.createJobEventStore();
transientEventStore.reset("run-transient", "monomer_monte_carlo");
const transientStructureEvent = {
  version: 1,
  run: "run-transient",
  module: "monomer_monte_carlo",
  sequence: 1,
  timestamp: "2026-07-10T12:00:00Z",
  channel: "structure",
  topic: "structure_ngl",
  operation: "append",
  replay: false,
  payload: { frame_index: 1, coordinates: [0, 1, 2] }
};
transientEventStore.apply(transientStructureEvent);
transientEventStore.apply(Object.assign({}, transientStructureEvent, {
  sequence: 2,
  payload: { frame_index: 2, coordinates: [3, 4, 5] }
}));
assert.strictEqual(
  transientEventStore.snapshot().channels.structure.structure_ngl.items.length,
  1,
  "live non-replayable structure events retain only the newest runtime-store payload"
);
assert.strictEqual(
  transientEventStore.snapshot().channels.structure.structure_ngl.items[0].frame_index,
  2,
  "live non-replayable structure state advances to the newest frame"
);

const darkLayout = hooks.applyPlotlyTheme({
  legend: { bgcolor: "#ffffff", font: { color: "#ffffff" } },
  legend2: { bgcolor: "#ffffff", font: { color: "#ffffff" } },
  annotations: [{
    bgcolor: "rgba(255, 255, 255, 0.75)",
    font: { color: "#ffffff" },
    text: '<span style="color:rgb(55, 128, 191);">&#9679;</span> occupied convergence cells<br><span style="color:rgb(128, 0, 128);">&#9670;</span> new cells'
  }]
});
assert.strictEqual(
  darkLayout.legend.bgcolor,
  "#ffffff",
  "UI2 preserves explicit Plotly legend backgrounds from the figure"
);
assert.strictEqual(
  darkLayout.legend.font.color,
  "#17201d",
  "UI2 forces dark legend text when the legend background is light"
);
assert.strictEqual(
  darkLayout.legend2.font.color,
  "#17201d",
  "UI2 also fixes subplot legend text when a figure uses legend2"
);
assert.strictEqual(
  darkLayout.annotations[0].font.color,
  "#17201d",
  "UI2 fixes legacy Plotly annotation legends that use light backgrounds on dark themes"
);
window.__styleVars = {
  "--ui2-panel": "#ffffff",
  "--ui2-bg": "#f7f8fa",
  "--ui2-text": "#17201d",
  "--ui2-border": "#d8dfdc"
};
const lightLayout = hooks.applyPlotlyTheme({
  legend: { bgcolor: "#1a201f" },
  legend3: { bgcolor: "#1a201f" }
});
assert.strictEqual(
  lightLayout.legend.bgcolor,
  "#1a201f",
  "UI2 preserves explicit dark Plotly legend backgrounds on light themes"
);
assert.strictEqual(
  lightLayout.legend.font.color,
  "#eef4f1",
  "UI2 forces light legend text when the legend background is dark"
);
assert.strictEqual(
  lightLayout.legend3.font.color,
  "#eef4f1",
  "UI2 also fixes subplot legend text when a figure uses legend3"
);

assert.strictEqual(
  hooks.menuVisibleForSession({ id: "tools" }),
  true,
  "unrestricted UI2 menu groups are visible without session buckets"
);
assert.strictEqual(
  hooks.menuVisibleForSession({ id: "admin", restricted: "admin" }),
  false,
  "restricted UI2 menu groups are hidden until the current user is authorized"
);
hooks.state.session.restricted = ["admin"];
assert.strictEqual(
  hooks.menuVisibleForSession({ id: "admin", restricted: "admin" }),
  true,
  "restricted UI2 menu groups appear for matching appconfig restricted buckets"
);
assert.strictEqual(
  hooks.userConfigGroupVisible("beta", { userconfig: 1 }),
  false,
  "UI2 Settings hides the deprecated beta group even when appconfig marks it user configurable"
);
assert.strictEqual(
  hooks.userConfigGroupVisible("staff", { userconfig: 1 }),
  true,
  "UI2 Settings still shows other user configurable groups"
);
hooks.state.session.aiHelper = hooks.normalizeAiHelperStatus({ available: false, configured: false, user_preference: "on" });
assert.strictEqual(
  hooks.aiHelperEnabledForUser(),
  false,
  "AI Helper cannot be enabled by user preference when deployment availability is off"
);
hooks.state.session.aiHelper = hooks.normalizeAiHelperStatus({ available: true, configured: true, user_preference: "default" });
assert.strictEqual(
  hooks.aiHelperEnabledForUser(),
  true,
  "AI Helper is visible when deployment allows it and the user follows the default"
);
assert.strictEqual(
  hooks.state.session.aiHelper.endpoint_state,
  "unavailable",
  "AI Helper endpoint state defaults to unavailable when backend omits it"
);
hooks.state.session.aiHelper = hooks.normalizeAiHelperStatus({ available: true, configured: true, endpoint_state: "development_stub", user_preference: "default" });
assert.strictEqual(
  hooks.state.session.aiHelper.endpoint_state,
  "development_stub",
  "AI Helper preserves the development stub endpoint state"
);
assert.strictEqual(
  hooks.normalizeAiHelperEndpointState("configured"),
  "configured",
  "AI Helper accepts the configured endpoint state"
);
assert.strictEqual(
  hooks.normalizeAiHelperEndpointState("unexpected"),
  "unavailable",
  "AI Helper rejects unknown endpoint states"
);
hooks.state.session.aiHelper = hooks.normalizeAiHelperStatus({ available: true, configured: true, user_preference: "off" });
assert.strictEqual(
  hooks.aiHelperEnabledForUser(),
  false,
  "AI Helper is hidden when the user turns it off"
);
const aiHelperSanitizedValues = hooks.sanitizeAiHelperFormValues({
  runname: "run_0",
  pdbfile: "example.pdb",
  password: "hidden",
  api_token: "hidden",
  _uuid: "hidden"
});
assert.strictEqual(aiHelperSanitizedValues.runname, "run_0", "AI Helper context keeps ordinary run fields");
assert.strictEqual(aiHelperSanitizedValues.pdbfile, "example.pdb", "AI Helper context keeps ordinary file path fields");
assert.strictEqual(Object.prototype.hasOwnProperty.call(aiHelperSanitizedValues, "password"), false, "AI Helper context excludes password fields");
assert.strictEqual(Object.prototype.hasOwnProperty.call(aiHelperSanitizedValues, "api_token"), false, "AI Helper context excludes token fields");
assert.strictEqual(Object.prototype.hasOwnProperty.call(aiHelperSanitizedValues, "_uuid"), false, "AI Helper context excludes private UI fields");
hooks.state.moduleId = "";
hooks.state.activeMenuId = "";
hooks.state.runtimeOutputs = {};
hooks.state.jobEvents.reset("", "");
const aiHelperNoModuleContext = hooks.buildAiHelperContext("Hello world");
assert.strictEqual(aiHelperNoModuleContext.application, null, "AI Helper sends JSON null when application cannot be resolved");
assert.strictEqual(aiHelperNoModuleContext.module, null, "AI Helper sends JSON null when no module is loaded");
assert.strictEqual(aiHelperNoModuleContext.page, null, "AI Helper sends JSON null when no page or menu context is active");
assert.strictEqual(aiHelperNoModuleContext.run_context.status, "idle", "AI Helper reports idle run status without an active job");
assert.strictEqual(aiHelperNoModuleContext.run_context.last_status_message, null, "AI Helper sends JSON null when no status message is available");
assert.strictEqual(aiHelperNoModuleContext.output_analysis.available, false, "AI Helper reports no output analysis when no runtime outputs are available");
assert.strictEqual(aiHelperNoModuleContext.output_analysis.output_count, 0, "AI Helper output analysis starts with zero output fields");
hooks.state.moduleId = "pdbrx";
hooks.state.module = {
  fields: [
    { id: "run_report", role: "output", label: "Run report", type: "html" },
    { id: "download_files", role: "output", label: "Download files", type: "filelist" },
    { id: "api_token_result", role: "output", label: "Hidden output", type: "textarea" }
  ]
};
hooks.state.values = { runname: "", pdbfile: "example.pdb", api_token: "hidden" };
hooks.state.runtimeOutputs = {
  run_report: "<p>Finished PDBRx validation with 2 warnings.</p>",
  download_files: ["/private/project/run_0/full/path/output.pdb"],
  api_token_result: "hidden"
};
const aiHelperModuleContext = hooks.buildAiHelperContext("What next?");
assert.strictEqual(aiHelperModuleContext.module, "pdbrx", "AI Helper sends the active module id when one is loaded");
assert.strictEqual(aiHelperModuleContext.page, "pdbrx", "AI Helper uses the active module id as page context");
assert.strictEqual(aiHelperModuleContext.form_values.runname, "", "AI Helper preserves intentional empty form field values");
assert.strictEqual(aiHelperModuleContext.form_values.pdbfile, "example.pdb", "AI Helper carries ordinary module form values");
assert.strictEqual(Object.prototype.hasOwnProperty.call(aiHelperModuleContext.form_values, "api_token"), false, "AI Helper filters sensitive values from the submitted payload");
assert.strictEqual(aiHelperModuleContext.output_analysis.available, true, "AI Helper marks output analysis available when runtime outputs exist");
assert.strictEqual(aiHelperModuleContext.output_analysis.output_count, 2, "AI Helper output analysis filters sensitive output ids");
assert.strictEqual(aiHelperModuleContext.output_analysis.fields[0].summary, "Finished PDBRx validation with 2 warnings.", "AI Helper output analysis strips HTML from output summaries");
assert.strictEqual(aiHelperModuleContext.output_analysis.fields[1].summary, "Files: output.pdb", "AI Helper output analysis keeps filenames without full private paths");
const longOutput = hooks.aiHelperSummarizeOutputValue("x".repeat(450), { type: "textarea" });
assert.strictEqual(longOutput.truncated, true, "AI Helper output analysis truncates long output text");
assert(longOutput.text.length <= 403, "AI Helper output analysis keeps long summaries compact");
const pathOutput = hooks.aiHelperSummarizeOutputValue({ result: "/private/project/run_0/deep/result.dat" }, { type: "json" });
assert.strictEqual(pathOutput.text.includes("/private/project"), false, "AI Helper output analysis redacts private path prefixes in structured summaries");
assert.strictEqual(pathOutput.text.includes("[path:result.dat]"), true, "AI Helper output analysis preserves useful path basenames");
const normalizedUsage = hooks.normalizeAiHelperUsage({ usage: { input_tokens: "12", output_tokens: 8, cached_input_tokens: 11, account_remaining_tokens: 1000, account_cumulative_tokens: 2500, estimated_cost_usd: 0.00000235, account_cumulative_cost_usd: 0.0012 } });
assert.strictEqual(normalizedUsage.input_tokens, 12, "AI Helper normalizes input token counts");
assert.strictEqual(normalizedUsage.output_tokens, 8, "AI Helper normalizes output token counts");
assert.strictEqual(normalizedUsage.total_tokens, null, "AI Helper leaves missing total token counts null");
assert.strictEqual(normalizedUsage.remaining_tokens, 1000, "AI Helper normalizes account remaining token counts when supplied");
assert.strictEqual(normalizedUsage.cumulative_tokens, 2500, "AI Helper normalizes cumulative account token counts when supplied");
assert.strictEqual(normalizedUsage.cached_input_tokens, 11, "AI Helper normalizes cached input token counts when supplied");
assert.strictEqual(normalizedUsage.cache_state, "warm", "AI Helper labels cached provider responses as warm");
assert.strictEqual(normalizedUsage.estimated_cost_usd, 0.00000235, "AI Helper normalizes per-request estimated costs when supplied");
assert.strictEqual(normalizedUsage.cumulative_cost_usd, 0.0012, "AI Helper normalizes cumulative estimated costs when supplied");
assert.strictEqual(normalizedUsage.has_usage, true, "AI Helper recognizes returned token usage");
assert.strictEqual(normalizedUsage.has_remaining, true, "AI Helper recognizes returned account remaining tokens");
assert.strictEqual(normalizedUsage.has_cumulative, true, "AI Helper recognizes returned cumulative account token counts");
assert.strictEqual(normalizedUsage.has_cost, true, "AI Helper recognizes returned cost estimates");
assert.strictEqual(
  hooks.aiHelperUsageSummary({ usage: { total_tokens: 12, cached_input_tokens: 11, account_cumulative_tokens: 2500, estimated_cost_usd: 0.00000235, account_cumulative_cost_usd: 0.0012 } }),
  "Token usage: 12 tokens used; remaining unavailable; 2500 cumulative; cache warm; 11 cached; \$0.000002 estimated; \$0.001200 cumulative cost.",
  "AI Helper displays provider token usage with cumulative account usage and estimated costs when available"
);
assert.strictEqual(
  hooks.aiHelperUsageSummary({ usage: { input_tokens: 256000, total_tokens: 256012, cached_input_tokens: 0 } }),
  "Token usage: 256012 tokens used; remaining unavailable; cache cold; 0 cached.",
  "AI Helper labels large uncached provider prompts as cold"
);
assert.strictEqual(
  hooks.aiHelperUsageSummary({ message: "ok" }),
  "Token usage: not reported by backend.",
  "AI Helper reports when backend does not provide token usage"
);
hooks.state.moduleId = "";
hooks.state.activeMenuId = "";
hooks.state.values = {};
hooks.state.runtimeOutputs = {};
hooks.state.session.restricted = [];

assert(
  source.includes('nodes.jobs?.addEventListener("click", () => openUtilityModule("sys_job_manager"));'),
  "top bar opens Job Manager as a utility overlay"
);
assert(
  source.includes('nodes.files?.addEventListener("click", () => openUtilityModule("sys_file_manager"));'),
  "top bar opens File Manager as a utility overlay"
);
assert(
  source.includes('legacyEndpoint("", "ajax/sys_config/sys_pull.php")') &&
    source.includes('url.searchParams.set("datetime", "0")') &&
    source.includes('input.value = payload.datetime'),
  "system utility serverdate fields use the legacy datetime pull endpoint"
);
assert(
  !source.includes('nodes.jobs?.addEventListener("click", () => loadModule("sys_job_manager"));'),
  "top bar no longer replaces the active module with Job Manager"
);
assert(
  source.includes('submitSystemModuleAction("reattach", [jobId], "sys_job_manager")'),
  "reattach uses the explicit Job Manager endpoint"
);
assert(
  source.includes('const targetWindow = newWindow ? reserveUi2Window() : null;') &&
    source.includes('await openAuthenticatedUi2Window({ switchValue, targetWindow });') &&
    source.includes('async function openAuthenticatedUi2Window({ switchValue = "", targetWindow = reserveUi2Window() } = {})') &&
    source.includes('const targetWindow = window.open("about:blank", createUuid(), features || undefined);') &&
    source.includes('await handoffSessionToWindow(targetWindow.name);') &&
    source.includes('targetWindow.location.replace(url.toString());'),
  "new-window reattach uses the shared authenticated popup handoff and navigation path"
);
assert(
  source.includes('function handoffSessionToWindow(targetWindowName)') &&
    source.includes('new URL("ajax/ui2_session_handoff.php", window.location.href).toString()') &&
    !source.includes('legacyEndpoint("", "ui2/ajax/ui2_session_handoff.php")') &&
    source.includes('formData.set("source_window", window.name);') &&
    source.includes('formData.set("target_window", targetWindowName);'),
  "new-window reattach resolves the UI2-local same-origin session handoff endpoint from either nested or sibling UI2 paths"
);
assert(
  source.includes('nodes.titleLink?.addEventListener("click", (event) => {') &&
    source.includes('openAuthenticatedUi2Window();'),
  "title-click opens another authenticated UI2 window through the shared handoff path"
);
assert(
  !source.includes('url.searchParams.set("_reqlogin", "1");'),
  "new-window reattach does not force a login after its session handoff"
);
assert.strictEqual(
  hooks.jobManagerEndpoint,
  "ajax/sys_config/sys_jobs2.php",
  "Job Manager uses the legacy details-capable job feed"
);
assert(
  source.includes('closeUtilityOverlay();\\n    if (target.project) {') &&
    source.includes('await loadModule(target.moduleId, { preserveSwitch: true });'),
  "reattach closes the utility overlay before switching to the attached module"
);
assert(
  source.includes('const restoredInput = await applySavedJobInput(target.uuid);') &&
    source.includes('notifyWorkbenchReattached(\\n        target.uuid,\\n        restoredInput,') &&
    source.includes('startJobPolling(target.uuid, form, status, true, !restoredInput, false);'),
  "reattach restores and publishes the complete saved-input payload before polling durable results"
);
assert(
  source.includes('function syncModuleRoute(moduleId, options = {})') &&
    source.includes('routeParams.delete("_switch");') &&
    source.includes('routeParams.set("module", moduleId);') &&
    source.includes('syncModuleRoute(moduleId, options);'),
  "ordinary module navigation records a reloadable module route after a successful load"
);
assert(
  source.includes('function syncMenuRoute(menuId)') &&
    source.includes('function syncReattachRoute(switchValue)') &&
    source.includes('syncMenuRoute(state.activeMenuId);') &&
    source.includes('syncReattachRoute(switchValue);'),
  "UI2 records mutually exclusive menu and reattachment routes"
);
assert(
  source.includes('function openSplashDialog()'),
  "ui2 provides a splash/login dialog helper"
);
assert.strictEqual(
  hooks.sameOriginApplicationUrl("auth/providers.php"),
  "https://example.test/sassie3/ui2/auth/providers.php",
  "external-auth manifests may use application-relative URLs"
);
assert.strictEqual(
  hooks.sameOriginApplicationUrl("https://identity.example/auth/providers.php"),
  "",
  "external-auth manifests reject cross-origin URLs"
);
const normalizedWorkspaces = hooks.normalizeGlobalWorkspaces({ workspaces: [
  { id: "analysis", label: "Analysis", url: "analysis/", context_handoff: true, presentation: "companion_window" },
  { id: "external", label: "External", url: "https://identity.example/workspace" },
  { id: "Bad Id", label: "Invalid", url: "invalid/" }
] });
assert.strictEqual(normalizedWorkspaces.length, 1, "global workspace manifests reject cross-origin and malformed entries");
assert.strictEqual(normalizedWorkspaces[0].url, "https://example.test/sassie3/ui2/analysis/", "global workspace URLs resolve against the UI2 application surface");
assert.strictEqual(normalizedWorkspaces[0].contextHandoff, true, "global workspaces may opt into a bounded context handoff");
assert.strictEqual(normalizedWorkspaces[0].presentation, "companion_window", "global workspaces may request the generic companion-window presentation");
const createProjectBlock = source.slice(
  source.indexOf("async function createLegacyProject"),
  source.indexOf("function showUtilityOverlay")
);
const selectProjectBlock = source.slice(
  source.indexOf("async function setLegacyProject"),
  source.indexOf("function validateModuleForm")
);
assert(
  createProjectBlock.includes("await loadGlobalWorkspaces();"),
  "successful project creation refetches project-scoped global workspace availability"
);
assert(
  selectProjectBlock.includes("await loadGlobalWorkspaces();"),
  "successful project selection refetches project-scoped global workspace availability"
);
hooks.state.session.project = "project_one";
const workspaceToken = hooks.storeGlobalWorkspaceHandoff(normalizedWorkspaces[0], { channelId: "channel-one" });
const workspaceHandoff = JSON.parse(window.__sessionStorage[`genapp.ui2.workspace.handoff.\${workspaceToken}`]);
assert.strictEqual(workspaceHandoff.workspace_id, "analysis", "workspace handoff records the validated workspace identity");
assert.strictEqual(workspaceHandoff.channel_id, "channel-one", "companion handoffs retain only their random context-channel identity");
assert.strictEqual(workspaceHandoff.context.project, "project_one", "workspace handoff carries the active project name without a server path");
assert.strictEqual(Object.prototype.hasOwnProperty.call(workspaceHandoff.context, "user_question"), false, "workspace handoff omits the AI Helper question field");
assert(
  source.includes('reserveUi2Window("popup=yes,width=1180,height=900,resizable=yes,scrollbars=yes")') &&
    source.includes("await handoffSessionToWindow(targetWindow.name);") &&
    source.includes("storage: targetWindow.sessionStorage") &&
    source.includes('type: "genapp-ui2-workspace-context"') &&
    source.includes("record.window.focus();"),
  "companion workspaces reuse authenticated new-window handoff, target-local context storage, refresh, and focus"
);
assert(
  source.includes('return `\${workspace.id}:\${stringValue(state.session.project)}`;'),
  "companion windows remain isolated by workspace and selected project"
);
assert.strictEqual(
  hooks.validExternalAuthWindowName("ui2-1788458967037-3b8937ce858c78"),
  "ui2-1788458967037-3b8937ce858c78",
  "external-auth callbacks may return the original bounded UI2 window name"
);
assert.strictEqual(
  hooks.validExternalAuthWindowName("unsafe/window?name"),
  "",
  "external-auth callback window names reject unsafe characters"
);
assert.strictEqual(hooks.createUuid(), "uuid-for-test", "UI2 UUID creation uses the browser UUID API when available");
const savedRandomUuid = window.crypto.randomUUID;
window.crypto.randomUUID = undefined;
window.crypto.getRandomValues = (bytes) => {
  for (let index = 0; index < bytes.length; index += 1) {
    bytes[index] = index;
  }
  return bytes;
};
assert.strictEqual(
  hooks.createUuid(),
  "00010203-0405-4607-8809-0a0b0c0d0e0f",
  "UI2 UUID fallback remains validator-compatible when randomUUID is unavailable"
);
window.crypto.randomUUID = savedRandomUuid;
delete window.crypto.getRandomValues;
window.location.href = "https://example.test/sassie3/ui2/?login_gov=success&ui2_auth_window=ui2-returned-window";
window.location.pathname = "/sassie3/ui2/";
window.location.search = "?login_gov=success&ui2_auth_window=ui2-returned-window";
window.name = "";
assert.strictEqual(hooks.restoreExternalAuthWindowName(), true, "external-auth callback restores a valid returned window");
assert.strictEqual(window.name, "ui2-returned-window", "external-auth callback restores the original UI2 tab namespace");
assert.strictEqual(window.location.search, "", "external-auth callback removes handoff metadata from the visible URL");
window.name = "ui2-test";
assert(
  source.includes('restoreExternalAuthWindowName();\\n    ensureWindowName();') &&
    source.includes('url.searchParams.delete("ui2_auth_window");'),
  "UI2 restores and removes a validated external-auth window handoff before session refresh"
);
assert.strictEqual(
  hooks.normalizeExternalAuthProviders({ providers: [
    { id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" },
    { id: "unsafe", label: "Unsafe", start_url: "https://identity.example/start" },
    { id: "Bad Id", label: "Invalid", start_url: "auth/invalid" }
  ] }).map((provider) => provider.id).join(","),
  "login-gov",
  "external-auth manifests retain only bounded, same-origin provider declarations"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    authentication_mode: "external_only",
    registration: "jit",
    providers: [{ id: "login-gov", label: "Sign in or create an account with Login.gov", start_url: "auth/login-gov/start.php" }],
    warning_banner: "Authorized use only."
  }).mode,
  "external_only",
  "an explicit complete policy enables external-only authentication"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    authentication_mode: "external_only",
    registration: "jit",
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }],
    managed_account_fields: ["email", "email", "unknown"]
  }).managedAccountFields.join(","),
  "email",
  "external-only authentication accepts only supported managed account fields"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    authentication_mode: "external_only",
    registration: "jit",
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }],
    logout_url: "auth/login-gov/logout.php"
  }).logoutUrl,
  "https://example.test/sassie3/ui2/auth/login-gov/logout.php",
  "external-only authentication accepts a same-origin application logout endpoint"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    authentication_mode: "external_only",
    registration: "jit",
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }],
    logout_url: "https://identity.example/logout"
  }).logoutUrl,
  "",
  "external-auth logout rejects a cross-origin endpoint"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }],
    logout_url: "auth/login-gov/logout.php"
  }).logoutUrl,
  "",
  "a providers-only manifest cannot replace local logout"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }],
    managed_account_fields: ["email"]
  }).managedAccountFields.length,
  0,
  "managed account fields cannot affect a non-opted-in legacy application"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    authentication_mode: "external_only",
    registration: "jit",
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }],
    warning_banner: "  Authorized use only.  "
  }).warningBanner,
  "Authorized use only.",
  "external-only authentication accepts a bounded application-owned warning banner"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }],
    warning_banner: "Must not appear for legacy authentication."
  }).warningBanner,
  "",
  "a warning banner cannot affect a non-opted-in legacy application"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({
    providers: [{ id: "login-gov", label: "Sign in with Login.gov", start_url: "auth/login-gov/start.php" }]
  }).mode,
  "legacy",
  "an existing providers-only manifest preserves legacy authentication"
);
assert.strictEqual(
  hooks.normalizeExternalAuthPolicy({ authentication_mode: "external_only", registration: "jit", providers: [] }).mode,
  "unavailable",
  "an invalid explicit external-only policy fails closed instead of exposing passwords"
);
assert(
  source.includes('appMap.directives?.ui2_auth_providers_url') &&
    source.includes('cache: "no-store"') &&
    source.includes('credentials: "same-origin"') &&
    source.includes('response.status === 404') &&
    source.includes('mode: "unavailable"') &&
    source.includes('renderExternalAuthProviders(overlay);'),
  "UI2 loads external providers only through the optional application manifest contract"
);
assert(
  source.includes('policy.mode === "external_only" && policy.logoutUrl') &&
    source.includes('logoutUrl.searchParams.set("window", window.name)') &&
    source.includes('window.location.assign(logoutUrl.toString())'),
  "UI2 completes local logout before following an opted-in same-origin external logout endpoint"
);
assert(
  source.includes('function renderSplashAuthentication(overlay)') &&
    source.includes('policy.mode !== "legacy"') &&
    source.includes('ui2-splash-external-auth') &&
    source.includes('warning.textContent = policy.warningBanner'),
  "UI2 replaces Login and Register and displays the warning only for an explicit external-only policy"
);
assert(
  !source.includes('container.dataset.loaded === "true"'),
  "reopening the Login dialog reapplies the resolved policy instead of leaving legacy controls hidden"
);
assert(
  source.includes('function renderPasswordControl(input)') &&
    source.includes('toggle.type = "button"') &&
    source.includes('input.type = visible ? "text" : "password"') &&
    source.includes('input.form?.addEventListener("reset", () => setVisible(false))') &&
    source.includes('resetPasswordControls(overlay);'),
  "ui2 password controls toggle visibility without submitting forms and reset to masked when forms or the Login dialog reset"
);
assert(
  source.includes('type === "password" ? renderPasswordControl(input) : input'),
  "ui2 applies the generic password control to declared password fields"
);
assert(
  source.includes('function splashFooterLines()'),
  "ui2 splash builds footer metadata from generated app details"
);
assert(
  source.includes('function normalizeSourceRevisionMetadata(payload)') &&
    source.includes('deploymentSourceRevision(component.componentId, revisions) || component.sourceRevision') &&
    source.includes('componentId === "genapp_zazzie"') &&
    source.includes('componentId === "genapp"'),
  "UI2 overlays deployment revisions onto application-owned release records"
);
assert(
  source.includes('appMap.generatedOn') &&
    source.includes('appMap.appRevision') &&
    source.includes('appMap.genappRevision'),
  "ui2 splash footer reads legacy generated-on and revision metadata"
);
assert(
  source.includes('openLoginDialog({ mandatory: true });'),
  "logged-out login actions open a mandatory login dialog"
);
assert(
  source.includes('overlay.classList.toggle("ui2-auth-overlay", mandatory);'),
  "mandatory login overlays obscure the application shell"
);
assert(
  source.includes('const requestedPasswordReset = formData.has("forgotpassword");') &&
    source.includes('if (requestedPasswordReset && !state.session.logon)') &&
    source.includes('forgotInput.checked = false;') &&
    source.includes('passwordInput.value = "";') &&
    source.includes('passwordInput.focus();'),
  "an accepted password-reset request returns UI2 to ordinary login mode before the next submission"
);
assert.strictEqual(
  hooks.loginRequiresPasswordChange({ _logon: "tester" }),
  true,
  "an authenticated response without -close requires a password change"
);
assert.strictEqual(
  hooks.loginRequiresPasswordChange({ _logon: "tester", "-close": 1 }),
  false,
  "an ordinary authenticated response with -close continues normally"
);
assert.strictEqual(
  hooks.loginRequiresPasswordChange({ status: "User not found" }),
  false,
  "a logged-out response never enters the password-change handoff"
);
assert.deepStrictEqual(
  hooks.requiredPasswordChangeFields([
    { id: "project" },
    { id: "changepassword" },
    { id: "password", repeat: "changepassword" },
    { id: "password1", repeat: "changepassword" },
    { id: "password2", repeat: "changepassword" },
    { id: "changeemail" }
  ]).map((field) => field.id),
  ["changepassword", "password", "password1", "password2"],
  "required password change uses only the existing Settings password fields"
);
assert.deepStrictEqual(
  Array.from(hooks.externalAuthManagedUserConfigFieldIds([
    { id: "changeemail" },
    { id: "email1", repeat: "changeemail" },
    { id: "email2", repeat: "changeemail" },
    { id: "changeproject" }
  ], { mode: "external_only", managedAccountFields: ["email"] })),
  ["changeemail", "email1", "email2"],
  "an opted-in identity provider removes the email controller and its repeated settings fields"
);
assert.strictEqual(
  hooks.externalAuthManagedUserConfigFieldIds([
    { id: "changeemail" },
    { id: "email1", repeat: "changeemail" }
  ], { mode: "external_only", managedAccountFields: [] }).size,
  0,
  "external-only applications retain email settings unless the manifest opts in"
);
assert(
  source.includes("Email is managed by the external identity provider and cannot be changed here."),
  "Settings explains why an opted-in managed email field is unavailable"
);
assert(
  source.includes('await openRequiredPasswordChange(authenticatedPassword, payload);') &&
    source.includes('allowBackdropClose: false') &&
    source.includes('allowEscapeClose: false') &&
    source.includes('hideClose: true') &&
    source.includes('requiredPasswordChange: true') &&
    source.includes('await continueAfterLogin(loginPayload);'),
  "temporary-password login requires Settings before pending navigation continues"
);
assert(
  source.includes('async function openRegisterDialog()'),
  "ui2 exposes a dedicated register dialog helper"
);
assert(
  source.includes('await fetchModuleDefinition("sys_register")') &&
    source.includes('await openRegisterDialog();'),
  "ui2 splash register loads the legacy sys_register module instead of reusing login"
);
assert(
  source.includes('allowBackdropClose: false') &&
    source.includes('overlayClass: "ui2-auth-overlay"') &&
    source.includes('onClose: () => {') &&
    source.includes('syncSplashForSession();'),
  "ui2 register dialog obscures the application shell and returns to the splash when it closes"
);
assert(
  source.includes('async function runLegacyCaptchaGate()') &&
    source.includes('ajax/sys_config/sys_captcha.php') &&
    source.includes('ajax/sys_config/sys_captcha_verify.php'),
  "ui2 register flow uses the legacy captcha challenge and verify endpoints"
);
assert(
  source.includes('if (String(module.captcha || "").toLowerCase() === "true")') &&
    source.includes('const verified = await runLegacyCaptchaGate();'),
  "ui2 register checks legacy captcha before submitting the real register request"
);
assert(
  source.includes('function applyLoginDialogMode(overlay, mandatory)'),
  "ui2 has a dedicated helper for mandatory login dialog state"
);
assert(
  source.includes('close.hidden = mandatory;') &&
    source.includes('cancel.hidden = mandatory;'),
  "mandatory login hides both close and cancel controls"
);
assert(
  source.includes('function syncSplashForSession()'),
  "ui2 reconciles splash visibility from session status"
);
assert(
  source.includes('renderSessionState();\\n      renderAiHelperAvailability();\\n      syncSplashForSession();'),
  "session refresh opens the splash for logged-out users"
);
assert(
  source.includes('response.status === 401 || response.status === 403') &&
    source.includes('updateSessionIdentity({ _logon: "", _project: "" });') &&
    source.includes('state.session.usergroups = [];'),
  "session authorization failures clear UI2's local authenticated identity"
);
assert(
  source.includes('if (state.session.logon) {\\n      hideSplashDialog();'),
  "session refresh hides the splash for logged-in users"
);
assert(
  source.includes('function stopSessionRuntime()'),
  "ui2 centralizes session-runtime cleanup"
);
assert(
  source.indexOf("stopSessionRuntime();") >= 0 &&
    source.indexOf("state.freshLoginAfterLogoff = true;", source.indexOf("stopSessionRuntime();")) >
      source.indexOf("stopSessionRuntime();") &&
    source.indexOf("openSplashDialog();", source.indexOf("state.freshLoginAfterLogoff = true;")) >
      source.indexOf("state.freshLoginAfterLogoff = true;"),
  "logoff stops active runtime polling and opens the splash dialog"
);
assert(
  source.includes('hideSplashDialog();\\n        await refreshSessionState();'),
  "successful login hides the splash dialog before refreshing session state"
);
assert(
  source.includes('state.freshLoginAfterLogoff = true;') &&
    source.includes('if (policy.mode === "external_only" && policy.logoutUrl)') &&
    source.indexOf('openSplashDialog();', source.indexOf('state.freshLoginAfterLogoff = true;')) >
      source.indexOf('state.freshLoginAfterLogoff = true;'),
  "logoff marks the next login as a fresh session"
);
assert(
  source.includes('function continueAfterLogin(payload = {})') &&
    source.includes('state.freshLoginAfterLogoff = false;\\n      await loadStartupModule();'),
  "login after logoff returns to the startup module instead of the old attached job"
);
assert(
  !source.includes('renderMenu();\\n    refreshSessionState();\\n    initWebSocket();') &&
    source.includes('async function loadStartupModule() {\\n    if (!state.session.loaded) {\\n      await refreshSessionState();'),
  "startup waits for one session refresh before routing directly to a requested module"
);

function job(id, moduleName, project, endSeconds, endText, duration) {
  return {
    id,
    cells: [
      { value: moduleName },
      { value: project },
      { value: "2026 Jun 28 10:00:00 UTC" },
      { value: "" },
      { value: endText || "" },
      { value: String(endSeconds || 0) },
      { value: duration || "0.5s" }
    ]
  };
}

const legacyJobColumns = [
  { index: 0, name: "actions", label: "Actions", hidden: false },
  { index: 1, name: "module", label: "Module", hidden: false },
  { index: 2, name: "project", label: "Project", hidden: false },
  { index: 3, name: "details", label: "Details", hidden: false },
  { index: 4, name: "start", label: "Start", hidden: false },
  { index: 5, name: "startnumeric", label: "Start numeric", hidden: true },
  { index: 6, name: "end", label: "End", hidden: false },
  { index: 7, name: "endnumeric", label: "End numeric", hidden: true },
  { index: 8, name: "duration", label: "Duration", hidden: false },
  { index: 9, name: "remoteip", label: "Remote IP", hidden: true },
  { index: 10, name: "resource", label: "Resource", hidden: true }
];

function legacyJob(id, moduleName, project, endSeconds, endText, duration, details, actions) {
  return {
    id,
    cells: [
      { value: actions || "→⇒⇓" },
      { value: moduleName },
      { value: project },
      { value: details || "" },
      { value: "2026 Jun 28 10:00:00 UTC" },
      { value: "1000" },
      { value: endText || "" },
      { value: String(endSeconds || 0) },
      { value: duration || "0.5s" },
      { value: "127.0.0.1" },
      { value: "host" }
    ]
  };
}

const now = 2000000;
const rows = [
  job("recent", "tools/data_interpolation", "hello", now - 1800, "", "0.7s"),
  job("same-day", "tools/data_interpolation", "hello", now - 12 * 3600, "", "0.75s"),
  job("old", "tools/data_interpolation", "hello", now - 3 * 86400, "", "0.8s"),
  job("running", "tools/data_interpolation", "hello", 0, "", "active")
];

assert.deepStrictEqual(
  hooks.filterJobRows(rows, { running: false, completed: "hour", project: "*all*", module: "*all*" }, now).map((row) => row.id),
  ["recent"],
  "completed-hour filter keeps only jobs completed in the last hour"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow(rows, undefined, now),
  "hour",
  "recent default selects Hour when an hour-old completed job exists"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow(rows.slice(1), undefined, now),
  "day",
  "recent default widens to Day when Hour is empty"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow([job("week-old", "tools/data_interpolation", "hello", now - 3 * 86400)], undefined, now),
  "week",
  "recent default widens to Week when Day is empty"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow([job("month-old", "tools/data_interpolation", "hello", now - 14 * 86400)], undefined, now),
  "month",
  "recent default widens to Month when Week is empty"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow([job("older", "tools/data_interpolation", "hello", now - 31 * 86400)], undefined, now),
  "*all*",
  "recent default falls back to All when completed jobs are older than a month"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow([job("running-only", "tools/data_interpolation", "hello", 0, "", "active")], undefined, now),
  "*all*",
  "recent default does not treat a running job as a completed result"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow([], undefined, now),
  "*all*",
  "recent default uses All for an empty job history"
);

assert.strictEqual(
  hooks.resolveRecentCompletedWindow([job("hour-boundary", "tools/data_interpolation", "hello", now - 3600)], undefined, now),
  "hour",
  "recent default includes a job completed exactly one hour ago"
);

assert.deepStrictEqual(
  hooks.filterJobRows(rows, { running: false, completed: "1", project: "*all*", module: "*all*" }, now).map((row) => row.id),
  ["recent", "same-day"],
  "legacy completed-days filter keeps only recent completed jobs"
);

assert.deepStrictEqual(
  hooks.filterJobRows(rows, { running: false, completed: "week", project: "*all*", module: "*all*" }, now).map((row) => row.id),
  ["recent", "same-day", "old"],
  "completed-week filter maps to the legacy seven-day window"
);

assert.deepStrictEqual(
  hooks.filterJobRows(rows, { running: true, completed: "*all*", project: "*all*", module: "*all*" }, now).map((row) => row.id),
  ["running"],
  "running filter keeps only active jobs"
);

assert.deepStrictEqual(
  hooks.filterJobRows(rows, { running: true, completed: "1", project: "*all*", module: "*all*" }, now).map((row) => row.id),
  ["running"],
  "running filter is not hidden by the completed-days filter"
);

assert.deepStrictEqual(
  hooks.filterJobRows(rows, { running: false, completed: "*all*", project: "hello", module: "tools/data_interpolation" }, now).map((row) => row.id),
  ["recent", "same-day", "old", "running"],
  "project and module filters match loaded row values"
);

const legacyRows = [
  legacyJob(
    "active-job",
    "simulate/monomer_monte_carlo",
    "<font color='red'>no_project_specified</font>",
    0,
    "18.2% (e.c. 1m 51.19s)",
    "active",
    "run_0/monomer_monte_carlo/",
    "→⇒⊗&#x1F512;"
  )
];
assert.deepStrictEqual(
  hooks.jobDisplayColumns(legacyJobColumns).map((column) => column.name),
  ["module", "project", "details", "start", "end", "duration"],
  "Job Manager displays Details while hiding legacy technical columns"
);

const jobThead = createNode("thead");
const jobTbody = createNode("tbody");
hooks.renderJobManagerTable(jobThead, jobTbody, legacyJobColumns, legacyRows);
assert(
  jobThead.children[0].children.map((cell) => cell.textContent).includes("Details"),
  "Job Manager renders the Details header"
);
assert(
  jobTbody.children[0].className.includes("ui2-job-row-running"),
  "running jobs get a row marker"
);
assert(
  jobTbody.children[0].className.includes("ui2-job-row-locked"),
  "locked jobs get a row marker"
);
assert(
  jobTbody.children[0].children.map((cell) => cell.textContent).includes("run_0/monomer_monte_carlo/"),
  "Job Manager renders Details values"
);
const projectCell = jobTbody.children[0].children.find((cell) => cell.textContent === "no_project_specified");
assert(projectCell, "Job Manager renders the project cell");
assert(
  projectCell.className.includes("ui2-job-project-red"),
  "locked running project is rendered in red"
);
const actionText = jobTbody.children[0].children[1].children.map((button) => button.textContent).join("");
assert(
  actionText.includes("⊗"),
  "running job renders the cancel action"
);
assert(
  actionText.includes("🔒"),
  "locked job renders the clear-lock action"
);

assert.strictEqual(
  hooks.moduleIdFromSwitchParts(["tools", "data_interpolation", "no_project_specified", "18a53955-2cca-4aa8-9783-1f31e46ba6ff"]),
  "data_interpolation",
  "legacy menu/module/project/job switch targets restore the module id"
);

assert.strictEqual(
  hooks.moduleIdFromSwitchParts(["data_interpolation", "no_project_specified", "18a53955-2cca-4aa8-9783-1f31e46ba6ff"]),
  "data_interpolation",
  "legacy module/project/job switch targets restore the module id"
);

const parentRows = {
  themetype: { dataset: { fieldId: "themetype", repeat: "changetheme" } },
  changetheme: { dataset: { fieldId: "changetheme" } }
};
const themeControl = {
  dataset: { fieldId: "themelight" },
  closest(selector) {
    if (selector === ".ui2-field") {
      return { dataset: { fieldId: "themelight", repeat: "themetype:light" } };
    }
    if (selector === "form") {
      return {
        querySelector(selectorText) {
          if (selectorText.includes('data-field-id="themetype"')) {
            return parentRows.themetype;
          }
          if (selectorText.includes('data-field-id="changetheme"')) {
            return parentRows.changetheme;
          }
          return null;
        }
      };
    }
    return null;
  }
};
assert.strictEqual(
  hooks.legacyUtilityFieldName(themeControl),
  "changetheme-themetype-light-themelight",
  "Settings submits nested theme repeat fields using the legacy PHP field name"
);

const passwordControl = {
  dataset: { fieldId: "password1" },
  closest(selector) {
    if (selector === ".ui2-field") {
      return { dataset: { fieldId: "password1", repeat: "changepassword" } };
    }
    if (selector === "form") {
      return { querySelector() { return { dataset: { fieldId: "changepassword" } }; } };
    }
    return null;
  }
};
assert.strictEqual(
  hooks.legacyUtilityFieldName(passwordControl),
  "changepassword-password1",
  "Settings submits direct repeat fields using the legacy PHP field name"
);

const selectControl = {
  dataset: { fieldId: "project", pullKey: "project" },
  value: "",
  children: [],
  appendChild(child) {
    this.children.push(child);
    return child;
  },
  set innerHTML(value) {
    this.children = [];
    this._html = String(value || "");
  }
};
hooks.state.session.project = "hello";
hooks.replaceSelectOptions(selectControl, ["alpha", "hello", "no_project_specified"]);
assert.deepStrictEqual(
  selectControl.children.map((option) => [option.value, option.text]),
  [["alpha", "alpha"], ["hello", "hello"], ["no_project_specified", "No project"]],
  "Settings project-sharing choices hide the legacy fallback label"
);
assert.strictEqual(selectControl.value, "hello", "Settings selects the current session project after pulling projects");

assert.strictEqual(
  JSON.stringify(hooks.normalizeFileList({ out: ["results/users/Joseph/min3.pdb"], extra: "results/users/Joseph/no_project_specified.tar" })),
  JSON.stringify(["results/users/Joseph/min3.pdb", "results/users/Joseph/no_project_specified.tar"]),
  "download file payloads can be object, array, or string shaped"
);

const links = hooks.fileDownloadLinks("results/users/Joseph/min3.pdb");
assert(links.includes("../results/users/Joseph/min3.pdb"), "download link targets the generated app path");
assert(links.includes("min3.pdb"), "download link labels the selected file");

window.GenAppUi2App.directives = window.GenAppUi2App.directives || {};
window.GenAppUi2App.directives.ui2_file_transfer_audit = "true";
const auditedLink = hooks.auditedDownloadUrl("../results/users/Joseph/min3.pdb");
assert(auditedLink.includes("/sassie3/ajax/sys_config/sys_transfer_audit.php?"), "opted-in result downloads use the authenticated audit endpoint");
assert(auditedLink.includes("target=results%2Fusers%2FJoseph%2Fmin3.pdb"), "audited downloads identify the app-relative result path");
assert(auditedLink.includes("window=ui2-test"), "audited downloads preserve the authenticated UI window");
assert.strictEqual(
  hooks.auditedDownloadUrl("https://other.example/results/users/Joseph/min3.pdb"),
  "https://other.example/results/users/Joseph/min3.pdb",
  "auditing never rewrites cross-origin links"
);
window.GenAppUi2App.directives.ui2_file_transfer_audit = "false";
assert.strictEqual(
  hooks.auditedDownloadUrl("../results/users/Joseph/min3.pdb"),
  "../results/users/Joseph/min3.pdb",
  "non-opted-in applications retain their existing download links"
);

assert.strictEqual(
  hooks.moduleSubmitEndpointFor({ executable: "sys_file_manager" }, "etc", "sys_file_manager"),
  "/sassie3/ajax/etc/sys_file_manager.php",
  "system utility submit endpoints can be computed without replacing the active module"
);
assert.strictEqual(
  hooks.moduleSubmitEndpointFor({ executable: "jobmonitor" }, "admin", "jobmonitor"),
  "/sassie3/ajax/admin/jobmonitor.php",
  "admin system module submit endpoints resolve through the generated admin wrapper"
);

document.body.children = [];
document.getElementById = function(id) {
  return querySelectorFrom(this.body, `#\${id}`) || querySelectorFrom(this.head, `#\${id}`);
};
const missingFileSubmitForm = createNode("form");
missingFileSubmitForm.id = "ui2-form";
const missingFileStatus = createNode("div");
missingFileStatus.id = "ui2-submit-status";
const missingFileControl = hooks.renderFileControl({ id: "pdbfile", type: "lrfile", required: "true" });
missingFileSubmitForm.append(missingFileControl, missingFileStatus);
document.body.appendChild(missingFileSubmitForm);
hooks.state.menuId = "build";
hooks.state.moduleId = "build_utilities";
hooks.state.module = { executable: "build_utilities" };
hooks.state.session = { logon: "Joseph", project: "no_project_specified" };
let scientificSubmitFetches = 0;
context.fetch = async () => {
  scientificSubmitFetches += 1;
  throw new Error("scientific submit should not fetch with a missing required file");
};
hooks.submitModule(missingFileSubmitForm).then((result) => {
  assert.strictEqual(result.ok, false, "UI2 scientific submit rejects missing required lrfile input");
  assert.match(result.error, /pdbfile.*Please select a file/, "UI2 scientific submit returns the required file validation message");
  assert.strictEqual(missingFileStatus.dataset.status, "error", "UI2 scientific submit marks the status as an input error");
  assert.strictEqual(scientificSubmitFetches, 0, "UI2 scientific submit does not contact the runtime after required-field failure");
});

document.body.children = [];
const staleForm = createNode("form");
staleForm.id = "ui2-form";
const staleInput = createNode("input");
staleInput.dataset.fieldId = "input_pdbfile";
staleInput.value = "";
staleForm.appendChild(staleInput);
document.body.appendChild(staleForm);
const selectedFileSubmitForm = createNode("form");
selectedFileSubmitForm.id = "ui2-form";
const selectedFileControl = hooks.renderFileControl({ id: "input_pdbfile", type: "lrfile", required: "true" });
selectedFileControl.querySelector(".ui2-file-picker input").value = "hiv1_gag_charmm27.pdb";
selectedFileControl.querySelector(".ui2-native-file").value = "";
selectedFileControl.querySelector(".ui2-native-file").files = ["hiv1_gag_charmm27.pdb"];
selectedFileSubmitForm.appendChild(selectedFileControl);
document.body.appendChild(selectedFileSubmitForm);
hooks.state.module = {
  fields: [{ id: "input_pdbfile", type: "lrfile", required: "true" }]
};
hooks.syncValues(selectedFileSubmitForm);
assert.strictEqual(
  hooks.state.values.input_pdbfile,
  "hiv1_gag_charmm27.pdb",
  "UI2 syncValues reads the submitted React form instead of an older document-level ui2-form"
);
hooks.state.session = { logon: "Joseph", project: "no_project_specified" };
hooks.state.serverSelections = {};
const selectedFileFormData = hooks.buildSubmitFormData(selectedFileSubmitForm, "selected-file-test-uuid");
assert.deepStrictEqual(
  selectedFileFormData.get("input_pdbfile"),
  ["hiv1_gag_charmm27.pdb"],
  "UI2 submit FormData sends the selected local lrfile after preserving the visible value"
);

hooks.state.values = { interval: 5 };
hooks.state.session = { logon: "Joseph", project: "no_project_specified" };
hooks.state.serverSelections = {};
hooks.state.module = {
  executable: "jobmonitor",
  docrootexecutable: "ajax/sys_config/sys_jobmonitor.php"
};
const adminFormData = hooks.buildSubmitFormData({
  querySelectorAll() {
    return [];
  }
}, "admin-test-uuid");
assert.strictEqual(
  adminFormData.get("_docrootexecutable"),
  "ajax/sys_config/sys_jobmonitor.php",
  "admin system module submits carry the legacy docroot executable to the generated wrapper"
);

assert.strictEqual(
  hooks.moduleActionEndpointFor("action_demo"),
  "/sassie3/ajax/action/action_demo.php",
  "UI2 action endpoints resolve through the app-level legacy ajax action root"
);
hooks.state.values = { sample: "alpha", extra: "beta" };
hooks.state.session = { logon: "Joseph", project: "precheck_project" };
hooks.state.serverSelections = {};
const allActionFormData = hooks.buildActionFormData({
  querySelectorAll() {
    return [];
  }
}, { id: "precheck", actiondata: "_allformdata" });
assert.deepStrictEqual(allActionFormData.get("sample"), ["alpha"], "UI2 action all-form payload includes current field values");
assert.deepStrictEqual(allActionFormData.get("extra"), ["beta"], "UI2 action all-form payload includes additional active values");
assert.strictEqual(allActionFormData.get("_action"), "precheck", "UI2 action payload names the requested action");
assert.strictEqual(allActionFormData.get("_logon"), "Joseph", "UI2 action payload carries the refreshed legacy logon");
assert.strictEqual(allActionFormData.get("_project"), "precheck_project", "UI2 action payload carries the current project");
assert.strictEqual(allActionFormData.get("_uuid"), undefined, "UI2 action payload stays outside the Job Manager uuid path");

const selectedActionFormData = hooks.buildActionFormData({
  querySelectorAll() {
    return [];
  }
}, { id: "conditional_precheck", actiondata: "sample" });
assert.deepStrictEqual(selectedActionFormData.get("sample"), ["alpha"], "UI2 action selected payload includes requested fields");
assert.strictEqual(selectedActionFormData.get("extra"), undefined, "UI2 action selected payload excludes unrequested fields");

const payloadFiles = hooks.payloadFileList({ outfile: "results/users/Joseph/min3.pdb" });
assert.strictEqual(JSON.stringify(payloadFiles), JSON.stringify(["results/users/Joseph/min3.pdb"]), "single outfile payloads are accepted");

const nestedPayloadFiles = hooks.payloadFileList({
  _status: "complete",
  output: {
    fields: {
      outfiles: ["results/users/Joseph/no_project_specified/min3.pdb"]
    }
  }
});
assert.strictEqual(
  JSON.stringify(nestedPayloadFiles),
  JSON.stringify(["results/users/Joseph/no_project_specified/min3.pdb"]),
  "nested outfile payloads from async system jobs are accepted"
);

assert.strictEqual(
  hooks.serverSelectionDisplayPath("Li9zYW5zX2RhdGEuc3Vi", "<i>Server</i>: sans_data.sub"),
  "sans_data.sub",
  "server file replay prefers the legacy html display label"
);

const mergedInputPayload = hooks.mergeSavedInputPayloads(
  { _getinput: { run_name: "run_0" } },
  {
    _getinput: {
      _selaltval_data_file_name: "data_file_name_altval",
      data_file_name_altval: ["Li9zYW5zX2RhdGEuc3Vi"],
      _html_data_file_name_altval: "<i>Server</i>: sans_data.sub"
    }
  }
);
assert.strictEqual(
  JSON.stringify(mergedInputPayload._getinput),
  JSON.stringify({
    run_name: "run_0",
    _selaltval_data_file_name: "data_file_name_altval",
    data_file_name_altval: ["Li9zYW5zX2RhdGEuc3Vi"],
    _html_data_file_name_altval: "<i>Server</i>: sans_data.sub"
  }),
  "attach replay merges direct saved-input logs over incomplete get_results input"
);

hooks.state.module = {
  fields: [
    { id: "reference_pdb", type: "lrfile" },
    { id: "notes", type: "text" }
  ]
};
hooks.state.values = {
  reference_pdb: "no_project_specified/bundle/reference.pdb",
  notes: "default note"
};
const savedInputSummary = hooks.savedInputSummaryValues({
  run_name: "reattached_run",
  _selaltval_reference_pdb: "reference_pdb_altval",
  reference_pdb_altval: ["Li9idW5kbGUvcmVmZXJlbmNlLnBkYg=="]
});
assert.strictEqual(
  savedInputSummary.reference_pdb,
  "no_project_specified/bundle/reference.pdb",
  "reattachment summary includes the restored display value for a server-selected file"
);
assert.strictEqual(
  Object.prototype.hasOwnProperty.call(savedInputSummary, "notes"),
  false,
  "reattachment summary does not add unrelated active-form defaults"
);

const replayControl = {
  type: "text",
  value: "",
  dataset: { fieldId: "data_file_name" },
  closest(selector) {
    return selector === "#ui2-form" ? {} : null;
  },
  dispatchEvent(event) {
    this.lastEvent = event.type;
  }
};
document.querySelectorAll = (selector) => (
  selector === "[data-field-id=\\"data_file_name\\"]" ? [replayControl] : []
);
document.getElementById = () => null;
hooks.state.module = {
  fields: [
    { id: "data_file_name", type: "lrfile" }
  ]
};
hooks.state.serverSelections = {};
hooks.applyInputPayload({
  run_name: "run_0",
  _selaltval_data_file_name: "data_file_name_altval",
  data_file_name_altval: ["Li9zYW5zX2RhdGEuc3Vi"],
  _html_data_file_name_altval: "<i>Server</i>: sans_data.sub"
});
assert.strictEqual(replayControl.value, "sans_data.sub", "attach replay restores the visible server file label");
assert.strictEqual(
  hooks.state.serverSelections["data_file_name:"].encodedPath,
  "Li9zYW5zX2RhdGEuc3Vi",
  "attach replay restores the server selection payload for later submit"
);

const scalarConditionalReplayCases = [
  {
    name: "checkbox-controlled",
    values: { use_optional_file: true },
    fields: [
      { id: "use_optional_file", type: "checkbox", repeater: "true" },
      { id: "optional_file", type: "lrfile", repeat: "use_optional_file" }
    ]
  },
  {
    name: "listbox-controlled",
    values: { source_kind: "file" },
    fields: [
      { id: "source_kind", type: "listbox", repeater: "true" },
      { id: "optional_file", type: "lrfile", repeat: "source_kind:file" }
    ]
  },
  {
    name: "compound-conditioned",
    values: { use_optional_file: true, source_kind: "file" },
    fields: [
      { id: "use_optional_file", type: "checkbox", repeater: "true" },
      { id: "source_kind", type: "listbox", repeater: "true" },
      { id: "optional_file", type: "lrfile", repeat: "use_optional_file && source_kind:file" }
    ]
  }
];
scalarConditionalReplayCases.forEach((testCase) => {
  const control = {
    type: "text",
    value: "",
    dataset: { fieldId: "optional_file" },
    closest(selector) {
      return selector === "#ui2-form" ? {} : null;
    },
    dispatchEvent(event) {
      this.lastEvent = event.type;
    }
  };
  document.querySelectorAll = (selector) => (
    selector === "[data-field-id=\\\"optional_file\\\"]" ? [control] : []
  );
  hooks.state.module = { fields: testCase.fields };
  hooks.state.values = testCase.values;
  hooks.state.serverSelections = {};
  const payload = {
    _selaltval_optional_file: "optional_file_altval",
    optional_file_altval: ["Li9vcHRpb25hbC5kYXQ="],
    _html_optional_file_altval: "<i>Server</i>: optional.dat"
  };
  hooks.applyInputPayload(payload);
  hooks.state.values.optional_file = control.value;
  assert.strictEqual(
    control.value,
    "optional.dat",
    "UI2 reattach restores a " + testCase.name + " scalar server-file label"
  );
  assert.strictEqual(
    hooks.state.serverSelections["optional_file:"].encodedPath,
    "Li9vcHRpb25hbC5kYXQ=",
    "UI2 reattach keeps a " + testCase.name + " scalar server file unindexed"
  );
  assert.strictEqual(
    hooks.state.serverSelections["optional_file:0"],
    undefined,
    "UI2 reattach does not invent row zero for a " + testCase.name + " scalar server file"
  );
  assert.strictEqual(
    hooks.savedInputSummaryValues(payload).optional_file,
    "optional.dat",
    "UI2 reattach includes a " + testCase.name + " scalar server file in the submitted-input summary"
  );
  assert.deepStrictEqual(
    hooks.savedInputRestoreWarnings({ optional_file: ["optional.dat"] }),
    [],
    "UI2 does not warn for a restored " + testCase.name + " scalar server file"
  );
});
hooks.state.module = { fields: scalarConditionalReplayCases[0].fields };
hooks.state.serverSelections = {};
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings({ optional_file: ["optional.dat"] }),
  ["optional_file (optional.dat) was selected from this browser and must be selected again before submitting a new run."],
  "UI2 still warns for a conditional scalar file that has no restored server selection"
);

const conditionalSummaryRows = {
  prepared_file: {
    classList: { contains: (name) => name === "ui2-hidden" }
  },
  reduced_file: {
    classList: { contains: () => false }
  }
};
const conditionalSummaryForm = {
  querySelector(selector) {
    return Object.entries(conditionalSummaryRows).find(([id]) => (
      selector.includes(`data-field-id=\"\${id}\"`)
    ))?.[1] || null;
  }
};
document.getElementById = (id) => id === "ui2-form" ? conditionalSummaryForm : null;
hooks.state.module = {
  fields: [
    { id: "input_mode", type: "listbox", repeater: "true" },
    { id: "prepared_file", label: "Prepared file", type: "lrfile", repeat: "input_mode:prepared" },
    { id: "reduced_file", label: "Reduced file", type: "lrfile", repeat: "input_mode:reduced" },
    { id: "always_file", label: "Always file", type: "lrfile" }
  ]
};
hooks.state.serverSelections = {};
const conditionalSavedInputs = {
  input_mode: "reduced",
  prepared_file: ["remembered_prepared.dat"],
  reduced_file: ["submitted_reduced.dat"],
  always_file: ["always.dat"]
};
let filteredConditionalSummary = hooks.savedInputSummaryValues(conditionalSavedInputs);
assert.strictEqual(
  Object.prototype.hasOwnProperty.call(filteredConditionalSummary, "prepared_file"),
  false,
  "saved-input summaries omit an inactive scalar conditional file"
);
assert.deepStrictEqual(
  filteredConditionalSummary.reduced_file,
  ["submitted_reduced.dat"],
  "saved-input summaries retain the active scalar conditional file"
);
assert.deepStrictEqual(
  filteredConditionalSummary.always_file,
  ["always.dat"],
  "saved-input summaries retain an unconditional file"
);
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings(conditionalSavedInputs),
  [
    "Reduced file (submitted_reduced.dat) was selected from this browser and must be selected again before submitting a new run.",
    "Always file (always.dat) was selected from this browser and must be selected again before submitting a new run."
  ],
  "reselection warnings omit the inactive file and retain active and unconditional files"
);
hooks.state.serverSelections = {
  "reduced_file:": {
    id: "reduced_file",
    encodedPath: "Li9zdWJtaXR0ZWRfcmVkdWNlZC5kYXQ="
  }
};
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings(conditionalSavedInputs),
  ["Always file (always.dat) was selected from this browser and must be selected again before submitting a new run."],
  "an active restored server file remains exempt from the local-file warning"
);
hooks.state.serverSelections = {};

conditionalSummaryRows.prepared_file.classList.contains = () => false;
conditionalSummaryRows.reduced_file.classList.contains = (name) => name === "ui2-hidden";
filteredConditionalSummary = hooks.savedInputSummaryValues(Object.assign({}, conditionalSavedInputs, {
  input_mode: "prepared"
}));
assert.deepStrictEqual(
  filteredConditionalSummary.prepared_file,
  ["remembered_prepared.dat"],
  "switching the controller reverses which conditional file is reported"
);
assert.strictEqual(
  Object.prototype.hasOwnProperty.call(filteredConditionalSummary, "reduced_file"),
  false,
  "switching the controller omits the newly inactive conditional file"
);

document.getElementById = () => null;
filteredConditionalSummary = hooks.savedInputSummaryValues(conditionalSavedInputs);
assert.deepStrictEqual(
  filteredConditionalSummary.prepared_file,
  ["remembered_prepared.dat"],
  "an unavailable renderer row fails open for saved-input compatibility"
);
document.querySelectorAll = (selector) => (
  selector === "[data-field-id=\\\"data_file_name\\\"]" ? [replayControl] : []
);

hooks.state.module = {
  fields: [
    { id: "pdbfile", label: "Coordinate file", type: "lrfile" }
  ]
};
hooks.state.serverSelections = {};
assert.strictEqual(
  hooks.savedInputRestoreError({}, "local-file-run", { pdbfile: ["coordinate.pdb"] }),
  "",
  "UI2 reserves a restore error for unavailable saved input instead of a browser-local file"
);
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings({ pdbfile: ["coordinate.pdb"] }),
  ["Coordinate file (coordinate.pdb) was selected from this browser and must be selected again before submitting a new run."],
  "UI2 reports a browser-local file as a nonfatal reselect warning"
);
hooks.state.serverSelections = {
  "pdbfile:": {
    id: "pdbfile",
    encodedPath: "Li4vcHJvamVjdC9jb29yZGluYXRlLnBkYg=="
  }
};
assert.strictEqual(
  hooks.savedInputRestoreWarnings({ pdbfile: ["coordinate.pdb"] }).length,
  0,
  "UI2 does not warn when the saved file selection has a server replay token"
);
hooks.state.serverSelections = {
  "pdbfile:1": {
    id: "pdbfile",
    encodedPath: "Li4vcHJvamVjdC9jb29yZGluYXRlMi5wZGI="
  }
};
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings({ pdbfile: ["coordinate_1.pdb", "coordinate_2.pdb"] }),
  ["Coordinate file (coordinate_1.pdb) was selected from this browser and must be selected again before submitting a new run."],
  "UI2 preserves per-row local-file warnings when a repeated field mixes local and server selections"
);

replayControl.value = "";
hooks.state.module = {
  fields: [
    { id: "data_file_name", type: "lrfile" }
  ]
};
hooks.state.serverSelections = {};
hooks.applyInputPayload({
  data_file_name_altval: ["Li9zYW5zX2RhdGEuc3Vi"],
  _html_data_file_name_altval: "<i>Server</i>: sans_data.sub"
});
assert.strictEqual(replayControl.value, "sans_data.sub", "attach replay restores server file labels without the selected-alt marker");
assert.strictEqual(
  hooks.state.serverSelections["data_file_name:"].encodedPath,
  "Li9zYW5zX2RhdGEuc3Vi",
  "attach replay restores server selection payloads without the selected-alt marker"
);

const dcdTextControl = {
  type: "text",
  value: "run_0.dcd",
  dataset: { fieldId: "dcdfile" },
  closest(selector) {
    return selector === "#ui2-form" ? {} : null;
  },
  dispatchEvent(event) {
    this.lastEvent = event.type;
  }
};
document.querySelectorAll = (selector) => (
  selector === "[data-field-id=\\"dcdfile\\"]" ? [dcdTextControl] : []
);
hooks.state.module = {
  fields: [
    { id: "dcdfile", type: "text" }
  ]
};
hooks.state.serverSelections = {};
hooks.applyInputPayload({
  dcdfile: "run_0.dcd",
  _selaltval_dcdfile: "dcdfile_altval",
  dcdfile_altval: ["Li9oaXYxX2dhZ19jaGFybW0yNy5wZGI="],
  _html_dcdfile_altval: "<i>Server</i>: hiv1_gag_charmm27.pdb"
});
assert.strictEqual(dcdTextControl.value, "run_0.dcd", "attach replay leaves MMC dcdfile text outputs as plain text");
assert.strictEqual(
  hooks.state.serverSelections["dcdfile:"],
  undefined,
  "attach replay does not restore server selections for non-file fields"
);

hooks.state.values = { dcdfile: "run_0.dcd" };
hooks.state.serverSelections = {
  "dcdfile:": {
    id: "dcdfile",
    type: "text",
    repeatIndex: null,
    encodedPath: "Li9oaXYxX2dhZ19jaGFybW0yNy5wZGI=",
    path: "hiv1_gag_charmm27.pdb"
  }
};
const dcdFormData = hooks.buildSubmitFormData({
  querySelectorAll() {
    return [];
  }
}, "dcd-test-uuid");
assert.deepStrictEqual(dcdFormData.get("dcdfile"), ["run_0.dcd"], "submit keeps MMC dcdfile as the text output name");
assert.strictEqual(dcdFormData.get("_selaltval_dcdfile"), undefined, "submit ignores stale server selections for non-file fields");
assert.strictEqual(dcdFormData.get("dcdfile_altval[]"), undefined, "submit omits stale non-file alt values");
assert.strictEqual(dcdFormData.get("_runtime_protocol"), "1", "UI2 submit advertises the versioned runtime protocol");
assert.deepStrictEqual(
  JSON.parse(dcdFormData.get("_runtime_capabilities")),
  ["job-events", "plot-append", "structure-frames"],
  "UI2 submit advertises event, incremental plot, and structure-frame capabilities"
);

hooks.state.values = {
  fraction_d2o: ["0.0", "0.2", "0.85", "1.0"],
  delta_rho: [
    ["2.551", "5.104"],
    ["1.383", "3.928"],
    ["-2.415", "0.109"],
    ["-3.292", "-0.773"]
  ]
};
hooks.state.serverSelections = {};
const matrixFormData = hooks.buildSubmitFormData({
  querySelectorAll() {
    return [];
  }
}, "matrix-test-uuid");
assert.deepStrictEqual(
  matrixFormData.get("fraction_d2o[]"),
  ["0.0", "0.2", "0.85", "1.0"],
  "UI2 retains the established flat repeated-value form"
);
assert.deepStrictEqual(
  matrixFormData.get("delta_rho[0][]"),
  ["2.551", "5.104"],
  "UI2 retains the first submitted matrix row"
);
assert.deepStrictEqual(
  matrixFormData.get("delta_rho[3][]"),
  ["-3.292", "-0.773"],
  "UI2 retains every submitted matrix row and column"
);
assert.strictEqual(
  matrixFormData.get("delta_rho[][]"),
  undefined,
  "UI2 does not flatten a matrix into one-cell rows"
);

document.body.children = [];
document.getElementById = function(id) {
  return querySelectorFrom(this.body, `#\${id}`) || querySelectorFrom(this.head, `#\${id}`);
};
const matrixSubmitForm = createNode("form");
matrixSubmitForm.id = "ui2-form";
document.body.appendChild(matrixSubmitForm);
ui2FormControl(matrixSubmitForm, "number_of_contrast_points_stuhrmann", "4");
ui2FormControl(matrixSubmitForm, "number_of_components_stuhrmann", "2");
const matrixSubmit = ui2IntegerpairMatrixRow();
matrixSubmit.matrixRow._ui2RepeatTableController = {
  id: "mpair_stuhrmann",
  type: "integerpair",
  calc: "number_of_contrast_points_stuhrmann,number_of_components_stuhrmann",
  headers: {}
};
matrixSubmit.matrixRow._ui2RepeatTableFields = [{
  id: "delta_rho_sturhmann",
  type: "text",
  default: [
    ["2.551", "5.104"],
    ["1.383", "3.928"],
    ["-2.415", "0.109"],
    ["-3.292", "-0.773"]
  ]
}];
matrixSubmit.matrixWrap = matrixSubmit.matrixRow.querySelector(".ui2-matrix-wrap");
matrixSubmit.matrixWrap._ui2RepeatMatrixField = matrixSubmit.matrixRow._ui2RepeatTableFields[0];
matrixSubmit.matrixWrap._ui2RepeatMatrixController = matrixSubmit.matrixRow._ui2RepeatTableController;
matrixSubmitForm.appendChild(matrixSubmit.matrixRow);
hooks.updateRepeatTables(
  matrixSubmitForm,
  {
    number_of_contrast_points_stuhrmann: "4",
    number_of_components_stuhrmann: "2"
  },
  new Map([[matrixSubmit.matrixRow, true]])
);
assert.strictEqual(
  matrixSubmitForm.querySelectorAll('input[data-field-id="delta_rho_sturhmann"]').length,
  8,
  "UI2 renders all MCA Stuhrmann matrix controls before collecting submit values"
);
assert.strictEqual(
  JSON.stringify(hooks.collectControlValues(matrixSubmitForm, () => true).delta_rho_sturhmann),
  JSON.stringify([
    ["2.551", "5.104"],
    ["1.383", "3.928"],
    ["-2.415", "0.109"],
    ["-3.292", "-0.773"]
  ]),
  "UI2 collects MCA Stuhrmann matrix controls as a nested matrix before repeat refresh"
);
hooks.syncValues();
assert.strictEqual(
  JSON.stringify(hooks.state.values.delta_rho_sturhmann),
  JSON.stringify([
    ["2.551", "5.104"],
    ["1.383", "3.928"],
    ["-2.415", "0.109"],
    ["-3.292", "-0.773"]
  ]),
  "UI2 syncValues preserves the nested MCA Stuhrmann matrix before submit"
);
const matrixControlFormData = hooks.buildSubmitFormData(matrixSubmitForm, "matrix-control-test-uuid");
assert.deepStrictEqual(
  matrixControlFormData.get("delta_rho_sturhmann[0][]"),
  ["2.551", "5.104"],
  "UI2 submits the first MCA Stuhrmann matrix row as one indexed row"
);
assert.deepStrictEqual(
  matrixControlFormData.get("delta_rho_sturhmann[3][]"),
  ["-3.292", "-0.773"],
  "UI2 submits the last MCA Stuhrmann matrix row as one indexed row"
);
assert.strictEqual(
  matrixControlFormData.get("delta_rho_sturhmann[][]"),
  undefined,
  "UI2 MCA control collection never degrades a matrix into one-cell rows"
);

hooks.state.values = {
  data_file_name: "stale-visible-value",
  sas_paths: "stale-server-path"
};
hooks.state.session = { logon: "Joseph", project: "repeat_project" };
hooks.state.module = {
  fields: [
    { id: "row_count", type: "integer", repeater: "true", tableize: "true" },
    { id: "data_file_name", type: "lrfile", repeat: "row_count" },
    { id: "sas_paths", type: "rpath", repeat: "row_count" }
  ]
};
const serverRepeatOne = btoa("./server_one.dat");
const serverRepeatTwo = btoa("./server_two.dat");
const serverRepeatThree = btoa("./server_three.dat");
hooks.state.serverSelections = {
  "data_file_name:0": {
    id: "data_file_name",
    type: "lrfile",
    repeatIndex: 0,
    encodedPath: serverRepeatOne,
    path: "server_one.dat"
  },
  "data_file_name:1": {
    id: "data_file_name",
    type: "lrfile",
    repeatIndex: 1,
    encodedPath: serverRepeatTwo,
    path: "server_two.dat"
  },
  "data_file_name:2": {
    id: "data_file_name",
    type: "lrfile",
    repeatIndex: 2,
    encodedPath: serverRepeatThree,
    path: "server_three.dat"
  },
  "sas_paths:0": {
    id: "sas_paths",
    type: "rpath",
    repeatIndex: 0,
    encodedPath: btoa("./sas/run_a"),
    path: "sas/run_a"
  },
  "sas_paths:1": {
    id: "sas_paths",
    type: "rpath",
    repeatIndex: 1,
    encodedPath: btoa("./sas/run_b"),
    path: "sas/run_b"
  }
};
assert.strictEqual(
  hooks.repeatFileSubmitId({ id: "data_file_name", type: "lrfile", repeat: "row_count" }, 2),
  "row_count-data_file_name-2",
  "UI2 gives every repeated file field a row-specific legacy submit id"
);
assert.strictEqual(
  hooks.repeatFileSubmitId({ id: "top_level_file", type: "lrfile" }, null),
  "top_level_file",
  "UI2 preserves the scalar submit id for a non-repeated file"
);
const repeatedFileFormData = hooks.buildSubmitFormData({
  querySelectorAll(selector) {
    if (selector !== ".ui2-native-file[data-field-id]") {
      return [];
    }
    return [
      {
        dataset: { fieldId: "data_file_name", repeatTableIndex: "1" },
        files: ["local_two.dat"]
      }
    ];
  }
}, "repeat-file-test-uuid");
assert.deepStrictEqual(
  repeatedFileFormData.get("row_count-data_file_name-0_altval[]"),
  [serverRepeatOne],
  "UI2 submits the first repeated server file through its row-specific legacy key"
);
assert.deepStrictEqual(
  repeatedFileFormData.get("row_count-data_file_name-2_altval[]"),
  [serverRepeatThree],
  "UI2 submits the later repeated server file through its row-specific legacy key"
);
assert.deepStrictEqual(
  repeatedFileFormData.get("row_count-data_file_name-1"),
  ["local_two.dat"],
  "UI2 submits a repeated local file through its original row-specific legacy key"
);
assert.strictEqual(
  repeatedFileFormData.get("data_file_name_altval[]"),
  undefined,
  "UI2 does not collapse repeated server files into one receiver-incompatible array"
);
assert.deepStrictEqual(
  repeatedFileFormData.get("sas_paths[]"),
  [btoa("./sas/run_a"), btoa("./sas/run_b")],
  "UI2 repeated submit preserves repeated server rpath values"
);
assert.deepStrictEqual(
  repeatedFileFormData.get("_decodepath_sas_paths"),
  ["", ""],
  "UI2 repeated rpath submit keeps the decode marker for each selected row"
);
assert.strictEqual(
  hooks.state.serverSelections["data_file_name:1"],
  undefined,
  "UI2 local repeated file rows clear only the matching server selection row"
);

const plainFileTable = hooks.renderTableizedRepeater({
  controller: { id: "row_count", type: "integer", default: 2, repeater: "true", tableize: "true" },
  fields: [
    { id: "source_kind", type: "listbox", values: "prepared data~prepared~raw data~raw", repeat: "row_count" },
    { id: "data_file_name", type: "lrfile", repeat: "row_count" },
    { id: "concentration", type: "float", repeat: "row_count" }
  ]
}, "input");
assert.strictEqual(
  plainFileTable.classList.contains("ui2-repeat-table-has-file"),
  true,
  "UI2 marks a file-bearing repeated table for generic responsive file-column styling"
);
assert.strictEqual(
  plainFileTable.querySelector(".ui2-repeat-table-file-cell") !== null,
  true,
  "UI2 marks each repeated file cell without using a module-specific selector"
);
assert.strictEqual(
  plainFileTable.querySelector(".ui2-select") !== null,
  true,
  "UI2 renders a generic repeated listbox alongside file inputs without module-specific markup"
);
assert.strictEqual(
  plainFileTable.querySelector('[data-repeat-table-field="data_file_name"]').dataset.repeatTableLabel,
  "data_file_name",
  "UI2 gives narrow repeated rows a generic field label without application-specific markup"
);

hooks.state.values = {
  row_count: "3",
  source_kind: ["prepared", "raw", "prepared"],
  prepared_file: ["prepared_local.dat", "", ""],
  raw_file: ["", "raw_server.dat", ""],
  scale: ["", "1.25", ""]
};
hooks.state.module = {
  fields: [
    { id: "row_count", type: "integer", repeater: "true", tableize: "true" },
    { id: "source_kind", type: "listbox", repeat: "row_count" },
    { id: "prepared_file", type: "lrfile", repeat: "row_count", repeatcondition: "source_kind:prepared" },
    { id: "raw_file", type: "lrfile", repeat: "row_count", repeatcondition: "source_kind:raw" },
    { id: "scale", type: "float", repeat: "row_count", repeatcondition: "source_kind:raw" }
  ]
};
hooks.state.serverSelections = {
  "raw_file:1": {
    id: "raw_file",
    type: "lrfile",
    repeatIndex: 1,
    encodedPath: serverRepeatTwo,
    path: "raw_server.dat"
  }
};
const conditionedFileFormData = hooks.buildSubmitFormData({
  querySelectorAll(selector) {
    if (selector === ".ui2-native-file[data-field-id]") {
      return [{
        dataset: { fieldId: "prepared_file", repeatTableIndex: "0" },
        disabled: false,
        files: ["prepared_local.dat"]
      }];
    }
    if (selector === '[data-field-id="raw_file"]') {
      return [{ dataset: { repeatTableIndex: "1" }, disabled: false }];
    }
    return [];
  }
}, "conditioned-file-test-uuid");
assert.deepStrictEqual(
  conditionedFileFormData.get("row_count-prepared_file-0"),
  ["prepared_local.dat"],
  "UI2 submits an opted-in local file through the indexed legacy repeater key"
);
assert.deepStrictEqual(
  conditionedFileFormData.get("row_count-raw_file-1_altval[]"),
  [serverRepeatTwo],
  "UI2 submits an opted-in server file through the indexed legacy repeater key"
);
assert.strictEqual(
  conditionedFileFormData.get("prepared_file[]"),
  undefined,
  "UI2 replaces dense display placeholders with indexed conditional file transport"
);
assert.deepStrictEqual(
  conditionedFileFormData.get("scale[]"),
  ["", "1.25", ""],
  "UI2 preserves dense scalar row alignment for conditioned table cells"
);

function conditionedTableCell(fieldId, condition, index) {
  const cell = createNode("td");
  cell.dataset.repeatTableField = fieldId;
  cell.dataset.repeatTableIndex = String(index);
  if (condition) cell.dataset.repeatcondition = condition;
  return cell;
}

function conditionedTableHeader(fieldId) {
  const header = createNode("th");
  header.dataset.repeatTableHeader = fieldId;
  return header;
}

const conditionedTable = createNode("div");
conditionedTable.classList.add("ui2-tableized-repeater");
conditionedTable._ui2RepeatTableFields = [
  { id: "source_kind", type: "listbox", repeat: "row_count" },
  { id: "prepared_file", type: "lrfile", repeat: "row_count", repeatcondition: "source_kind:prepared" },
  { id: "raw_file", type: "lrfile", repeat: "row_count", repeatcondition: "source_kind:raw" },
  { id: "scale", type: "float", repeat: "row_count", repeatcondition: "source_kind:raw" }
];
const conditionedHeaderRow = createNode("tr");
const sourceHeader = conditionedTableHeader("source_kind");
const preparedHeader = conditionedTableHeader("prepared_file");
const rawHeader = conditionedTableHeader("raw_file");
const scaleHeader = conditionedTableHeader("scale");
conditionedHeaderRow.append(sourceHeader, preparedHeader, rawHeader, scaleHeader);
const conditionedHead = createNode("thead");
conditionedHead.appendChild(conditionedHeaderRow);
const conditionedBody = createNode("tbody");
for (let index = 0; index < 2; index += 1) {
  const tableRow = createNode("tr");
  tableRow.append(
    conditionedTableCell("source_kind", "", index),
    conditionedTableCell("prepared_file", "source_kind:prepared", index),
    conditionedTableCell("raw_file", "source_kind:raw", index),
    conditionedTableCell("scale", "source_kind:raw", index)
  );
  conditionedBody.appendChild(tableRow);
}
const conditionedNativeTable = createNode("table");
conditionedNativeTable.append(conditionedHead, conditionedBody);
conditionedTable.appendChild(conditionedNativeTable);
const conditionedScope = createNode("div");
conditionedScope.appendChild(conditionedTable);

hooks.updateRepeatTableCellConditions(conditionedScope, {
  source_kind: ["prepared", "prepared"]
});
assert.strictEqual(preparedHeader.classList.contains("ui2-hidden"), false, "UI2 keeps the active conditional column header visible");
assert.strictEqual(rawHeader.classList.contains("ui2-hidden"), true, "UI2 collapses a conditional column with no active row cells");
assert.strictEqual(scaleHeader.classList.contains("ui2-hidden"), true, "UI2 collapses every inactive conditional scalar column");
assert.strictEqual(sourceHeader.classList.contains("ui2-hidden"), false, "UI2 leaves unconditional column headers visible");

hooks.updateRepeatTableCellConditions(conditionedScope, {
  source_kind: ["prepared", "raw"]
});
assert.strictEqual(preparedHeader.classList.contains("ui2-hidden"), false, "UI2 retains the prepared header for a mixed conditional table");
assert.strictEqual(rawHeader.classList.contains("ui2-hidden"), false, "UI2 retains the raw header when one row requires it");
assert.strictEqual(scaleHeader.classList.contains("ui2-hidden"), false, "UI2 retains a scalar header when one row requires it");

hooks.state.module = {
  fields: [
    { id: "data_file_name", type: "lrfile", repeat: "row_count" }
  ]
};
const repeatedReplayControls = [0, 1].map((repeatIndex) => ({
  type: "text",
  value: "",
  dataset: { fieldId: "data_file_name", repeatTableIndex: String(repeatIndex) },
  closest(selector) {
    return selector === "#ui2-form" ? {} : null;
  },
  dispatchEvent(event) {
    this.lastEvent = event.type;
  }
}));
document.querySelectorAll = (selector) => (
  selector === "[data-field-id=\\"data_file_name\\"]" ? repeatedReplayControls : []
);
hooks.state.serverSelections = {};
hooks.applyInputPayload({
  _selaltval_data_file_name: "data_file_name_altval",
  data_file_name_altval: [[serverRepeatOne], [serverRepeatTwo]],
  _html_data_file_name_altval: ["<i>Server</i>: server_one.dat", "<i>Server</i>: server_two.dat"]
});
assert.strictEqual(repeatedReplayControls[0].value, "server_one.dat", "UI2 reattach restores the first repeated server-file label");
assert.strictEqual(repeatedReplayControls[1].value, "server_two.dat", "UI2 reattach restores the second repeated server-file label");
assert.strictEqual(
  hooks.state.serverSelections["data_file_name:0"].encodedPath,
  serverRepeatOne,
  "UI2 reattach restores the first repeated server-file payload"
);
assert.strictEqual(
  hooks.state.serverSelections["data_file_name:1"].encodedPath,
  serverRepeatTwo,
  "UI2 reattach restores the second repeated server-file payload"
);

hooks.state.module = {
  fields: [
    { id: "row_count", type: "integer", repeater: "true", tableize: "true" },
    { id: "prepared_file", type: "lrfile", repeat: "row_count", repeatcondition: "source_kind:prepared" }
  ]
};
const conditionedReplayControl = {
  type: "text",
  value: "",
  dataset: { fieldId: "prepared_file", repeatTableIndex: "2" },
  closest(selector) {
    return selector === "#ui2-form" ? {} : null;
  },
  dispatchEvent(event) {
    this.lastEvent = event.type;
  }
};
document.querySelectorAll = (selector) => (
  selector === "[data-field-id=\\\"prepared_file\\\"]" ? [conditionedReplayControl] : []
);
hooks.state.serverSelections = {};
hooks.applyInputPayload({
  "_selaltval_row_count-prepared_file-2": "row_count-prepared_file-2_altval",
  "row_count-prepared_file-2_altval": [serverRepeatTwo],
  "_html_row_count-prepared_file-2_altval": "<i>Server</i>: prepared_row_3.dat"
});
assert.strictEqual(
  conditionedReplayControl.value,
  "prepared_row_3.dat",
  "UI2 reattach restores a row-conditioned server-file label at its original row"
);
assert.strictEqual(
  hooks.state.serverSelections["prepared_file:2"].encodedPath,
  serverRepeatTwo,
  "UI2 reattach restores a row-conditioned server-file payload at its original row"
);

hooks.state.module = {
  fields: [
    { id: "row_count", type: "integer", repeater: "true", tableize: "true" },
    { id: "data_file_name", label: "Data file", type: "lrfile", repeat: "row_count" }
  ]
};
const rowSpecificReplayControls = [0, 1, 2].map((repeatIndex) => ({
  type: "text",
  value: "",
  dataset: { fieldId: "data_file_name", repeatTableIndex: String(repeatIndex) },
  closest(selector) {
    return selector === "#ui2-form" ? {} : null;
  },
  dispatchEvent(event) {
    this.lastEvent = event.type;
  }
}));
document.querySelectorAll = (selector) => (
  selector === "[data-field-id=\\\"data_file_name\\\"]" ? rowSpecificReplayControls : []
);
hooks.state.serverSelections = {};
hooks.applyInputPayload({
  "_selaltval_row_count-data_file_name-0": "row_count-data_file_name-0_altval",
  "row_count-data_file_name-0_altval": [serverRepeatOne],
  "_html_row_count-data_file_name-0_altval": "<i>Server</i>: server_one.dat",
  "row_count-data_file_name-1": ["local_two.dat"],
  "_selaltval_row_count-data_file_name-2": "row_count-data_file_name-2_altval",
  "row_count-data_file_name-2_altval": [serverRepeatThree],
  "_html_row_count-data_file_name-2_altval": "<i>Server</i>: server_three.dat"
}, { reselectLocalFiles: true });
assert.strictEqual(rowSpecificReplayControls[0].value, "server_one.dat", "UI2 reattach restores the first current-format server file row");
assert.strictEqual(rowSpecificReplayControls[1].value, "local_two.dat", "UI2 reattach preserves the unavailable current-format local file label");
assert.strictEqual(rowSpecificReplayControls[2].value, "server_three.dat", "UI2 reattach restores the last current-format server file row");
assert.strictEqual(hooks.state.serverSelections["data_file_name:0"].encodedPath, serverRepeatOne, "UI2 restores the first current-format server token");
assert.strictEqual(hooks.state.serverSelections["data_file_name:2"].encodedPath, serverRepeatThree, "UI2 restores the last current-format server token");
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings({
    "_selaltval_row_count-data_file_name-0": "row_count-data_file_name-0_altval",
    "row_count-data_file_name-0_altval": [serverRepeatOne],
    "row_count-data_file_name-1": ["local_two.dat"],
    "_selaltval_row_count-data_file_name-2": "row_count-data_file_name-2_altval",
    "row_count-data_file_name-2_altval": [serverRepeatThree]
  }),
  ["Data file (local_two.dat) was selected from this browser and must be selected again before submitting a new run."],
  "UI2 warns only for current-format repeated local files"
);

const mergedRepeatedLocalInputs = hooks.mergeSavedInputPayloads(
  {
    _getinput: {
      "row_count-data_file_name-0": ["local_one.dat"],
      "row_count-data_file_name-1": ["local_two.dat"]
    }
  },
  {
    _getinput: {
      data_file_name: ["local_one.dat", "local_two.dat"]
    }
  }
)._getinput;
hooks.state.serverSelections = {};
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings(mergedRepeatedLocalInputs),
  [
    "Data file (local_one.dat) was selected from this browser and must be selected again before submitting a new run.",
    "Data file (local_two.dat) was selected from this browser and must be selected again before submitting a new run."
  ],
  "UI2 reports each repeated local file once when saved input sources contain identical aggregate and row values"
);

hooks.state.serverSelections = {
  "data_file_name:0": {
    id: "data_file_name",
    encodedPath: serverRepeatOne
  }
};
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings(mergedRepeatedLocalInputs),
  ["Data file (local_two.dat) was selected from this browser and must be selected again before submitting a new run."],
  "UI2 preserves one local warning when identical merged inputs mix a restored server row with a local row"
);

hooks.state.serverSelections = {};
const conflictingRepeatedLocalInputs = {
  ...mergedRepeatedLocalInputs,
  "row_count-data_file_name-1": ["different_local_two.dat"]
};
assert.deepStrictEqual(
  hooks.savedInputRestoreWarnings(conflictingRepeatedLocalInputs),
  [
    "Data file (local_one.dat) was selected from this browser and must be selected again before submitting a new run.",
    "Data file (local_two.dat) was selected from this browser and must be selected again before submitting a new run.",
    "Data file (different_local_two.dat) was selected from this browser and must be selected again before submitting a new run."
  ],
  "UI2 retains distinct warnings when aggregate and row-specific saved filenames disagree"
);

hooks.state.module = {
  fields: [
    { id: "late_row_count", type: "integer", repeater: "true", tableize: "true" },
    { id: "late_data_file", label: "Late data file", type: "lrfile", repeat: "late_row_count" }
  ]
};
hooks.state.view = { renderer: "react-workbench" };
hooks.state.serverSelections = {};
document.querySelectorAll = () => [];
hooks.applyInputPayload({
  "_selaltval_late_row_count-late_data_file-0": "late_row_count-late_data_file-0_altval",
  "late_row_count-late_data_file-0_altval": [serverRepeatOne],
  "_html_late_row_count-late_data_file-0_altval": "<i>Server</i>: late_server.dat",
  "late_row_count-late_data_file-1": ["late_local.dat"]
}, { reselectLocalFiles: true });
assert.strictEqual(
  hooks.state.serverSelections["late_data_file:0"].encodedPath,
  serverRepeatOne,
  "UI2 retains a repeated server selection while its React input section is unmounted"
);
const delayedServerRow = hooks.renderRepeatTableRow([hooks.state.module.fields[1]], 0);
const delayedServerDisplay = delayedServerRow.querySelector('[data-field-id="late_data_file"]');
const delayedServerSource = delayedServerRow.querySelector(".ui2-file-source");
assert.strictEqual(
  delayedServerDisplay.value,
  "late_server.dat",
  "a repeated file control mounted after reattach displays its retained server selection"
);
assert.strictEqual(delayedServerSource.textContent, "Server", "the delayed file control retains server identity");
assert.strictEqual(delayedServerSource.hidden, false, "the delayed file control exposes its restored server source");
const delayedLocalRow = hooks.renderRepeatTableRow([hooks.state.module.fields[1]], 1);
const delayedLocalWarning = delayedLocalRow.querySelector(".ui2-file-reselect-warning");
assert.strictEqual(delayedLocalWarning.hidden, false, "a delayed local-file row retains its reselection warning");
assert.match(delayedLocalWarning.textContent, /late_local\.dat/, "the delayed local-file warning identifies the unavailable file");
const delayedFileForm = createNode("form");
delayedFileForm.id = "ui2-form";
delayedFileForm.append(delayedServerRow, delayedLocalRow);
const delayedFileFormData = hooks.buildSubmitFormData(delayedFileForm, "delayed-file-test-uuid");
assert.deepStrictEqual(
  delayedFileFormData.get("late_row_count-late_data_file-0_altval[]"),
  [serverRepeatOne],
  "a delayed repeated server selection resubmits through its row-specific transport"
);

const singleRepeatedReplayControl = {
  type: "text",
  value: "",
  dataset: { fieldId: "experimental_data_file_array", repeatTableIndex: "0" },
  closest(selector) {
    return selector === "#ui2-form" ? {} : null;
  },
  dispatchEvent(event) {
    this.lastEvent = event.type;
  }
};
document.querySelectorAll = (selector) => (
  selector === "[data-field-id=\\\"experimental_data_file_array\\\"]" ? [singleRepeatedReplayControl] : []
);
hooks.state.module = {
  fields: [
    { id: "experimental_number_contrast_points", type: "integer", repeater: "true", tableize: "true" },
    { id: "experimental_data_file_array", type: "lrfile", repeat: "experimental_number_contrast_points" }
  ]
};
hooks.state.serverSelections = {};
hooks.applyInputPayload({
  _selaltval_experimental_data_file_array: "experimental_data_file_array_altval",
  experimental_data_file_array_altval: [serverRepeatOne],
  _html_experimental_data_file_array_altval: "<i>Server</i>: sans_data.sub"
});
assert.strictEqual(
  singleRepeatedReplayControl.value,
  "sans_data.sub",
  "UI2 reattach restores a single repeated server-file label"
);
assert.strictEqual(
  hooks.state.serverSelections["experimental_data_file_array:0"].encodedPath,
  serverRepeatOne,
  "UI2 reattach keeps a single repeated server-file selection in row zero"
);

hooks.state.values = { component_count: 3, note: "hook note" };
hooks.state.session = { logon: "Joseph", project: "hook_project" };
hooks.state.serverSelections = {};
hooks.state.module = {
  fields: [
    { id: "component_count", type: "integer" },
    { id: "data_file_name", type: "lrfile" }
  ]
};
const hookFormData = hooks.buildHookFormData({
  querySelectorAll() {
    return [];
  }
}, {
  id: "load_defaults",
  type: "button",
  hook: "hook_multicomponent_analysis.py",
  hookdata: "_allformdata",
  file: "lrfile"
}, {
  source: "server",
  encodedPath: serverRepeatOne
});
assert.strictEqual(hookFormData.get("hook"), "hook_multicomponent_analysis.py", "UI2 hook payload carries the configured hook script");
assert.deepStrictEqual(hookFormData.get("component_count"), ["3"], "UI2 hook all-form payload includes current values");
assert.strictEqual(hookFormData.get("_file_enc_to_load"), serverRepeatOne, "UI2 hook server-file payload uses the legacy encoded-file key");
assert.strictEqual(hookFormData.get("_project"), "hook_project", "UI2 hook payload carries the current project");


assert.strictEqual(hookFormData.get("_filedata_filename"), undefined, "server hook selection has no local filename metadata");
const localHookForm = hooks.buildHookFormData({ querySelectorAll() { return []; } },
  { hook: "hook_multicomponent_analysis.py" }, { source: "local", data: "profile bytes", filename: "profile.txt" });
assert.strictEqual(localHookForm.get("_filedata"), "profile bytes", "local hook content is unchanged");
assert.strictEqual(localHookForm.get("_filedata_filename"), "profile.txt", "local hook carries the selected basename");
const oldHookForm = hooks.buildHookFormData({ querySelectorAll() { return []; } },
  { hook: "hook_multicomponent_analysis.py" }, { source: "local", data: "" });
assert.strictEqual(oldHookForm.get("_filedata"), "", "empty local hook content is still submitted");
assert.strictEqual(oldHookForm.get("_filedata_filename"), undefined, "older callers need no filename metadata");

const inlineHookFileControl = hooks.renderHookButtonControl({
  id: "load_defaults",
  label: "read data from contrast calculator output file",
  type: "button",
  hook: "hook_multicomponent_analysis.py",
  hookdata: "_allformdata",
  file: "lrfile"
});
assert.strictEqual(
  inlineHookFileControl.querySelectorAll(".ui2-native-file").length,
  1,
  "UI2 hook file buttons render an inline local-file picker instead of a hook chooser popup"
);
assert.strictEqual(
  inlineHookFileControl.querySelectorAll("button").map((button) => button.textContent).join("|"),
  "Browse local files|Browse server",
  "UI2 hook lrfile buttons expose normal inline local/server choices"
);
assert.strictEqual(
  inlineHookFileControl.querySelector(".ui2-dialog-overlay"),
  null,
  "UI2 hook file buttons do not render a modal input chooser"
);

const dynamicGroup = {
  dataset: {
    outputFieldId: "dynamic_gallery",
    outputType: "plotly",
    dynamicIdPrefix: "fixture_plot",
    dynamicMax: "2",
    dynamicLabel: "Dynamic gallery"
  }
};
const dynamicItems = hooks.dynamicOutputItems(dynamicGroup, {
  items: [
    { label: "First plot", value: { data: [] } },
    { id: "custom_plot", label: "Custom plot", data: { data: [] } },
    { id: "ignored_plot", value: { data: [] } }
  ]
});
assert.strictEqual(dynamicItems.length, 2, "dynamic output items honor the declared max");
assert.strictEqual(dynamicItems[0].id, "fixture_plot_1", "dynamic output items generate ids from idprefix");
assert.strictEqual(dynamicItems[1].id, "custom_plot", "dynamic output items honor explicit safe ids");
assert.deepStrictEqual(dynamicItems[1].value, { data: [] }, "dynamic output items accept legacy data payload values");

const unsafeDynamicItems = hooks.dynamicOutputItems(dynamicGroup, [
  { id: "../bad id", value: "clean me" }
]);
assert.strictEqual(unsafeDynamicItems[0].id, "badid", "dynamic output explicit ids are sanitized");

const dynamicPlotRow = createNode("div");
dynamicPlotRow.className = "ui2-field ui2-output-field ui2-dynamic-output-row";
dynamicPlotRow.hidden = true;
const dynamicPlotGroup = createNode("div");
dynamicPlotGroup.dataset.plotFit = "pane";
dynamicPlotGroup.dataset.outputFieldId = "dynamic_gallery";
dynamicPlotGroup.dataset.outputType = "plotly";
dynamicPlotGroup.dataset.dynamicOutput = "true";
dynamicPlotGroup.dataset.dynamicIdPrefix = "fixture_plot";
dynamicPlotGroup.dataset.dynamicMax = "2";
dynamicPlotGroup.dataset.dynamicLabel = "Dynamic gallery";
dynamicPlotRow.appendChild(dynamicPlotGroup);
document.body.appendChild(dynamicPlotRow);
window.Plotly = {
  newPlot(output, data, layout, config) {
    output.data = data;
    output.layout = layout;
    output.config = config;
    return Promise.resolve(output);
  },
  react(output, data, layout, config) {
    output.data = data;
    output.layout = layout;
    output.config = config;
    return Promise.resolve(output);
  },
  Plots: { resize() {} }
};

const defaultDynamicPlotGroup = hooks.renderDynamicOutputGroup({
  id: "default_dynamic_plot",
  label: "Default dynamic plot",
  dynamicoutput: "true",
  idprefix: "default_plot",
  max: "1"
}, "plotly");
hooks.updateDynamicOutput(defaultDynamicPlotGroup, {
  items: [{ label: "Visible item label", value: { data: [] } }]
});
assert.strictEqual(
  defaultDynamicPlotGroup.querySelectorAll(".ui2-dynamic-output-label").length,
  1,
  "dynamic Plotly item labels remain visible by default"
);

const hiddenDynamicPlotGroup = hooks.renderDynamicOutputGroup({
  id: "hidden_dynamic_plot",
  label: "Hidden dynamic plot labels",
  dynamicoutput: "true",
  dynamic_item_labels: "hidden",
  idprefix: "hidden_plot",
  max: "1"
}, "plotly");
hooks.updateDynamicOutput(hiddenDynamicPlotGroup, {
  items: [{ label: "Retained payload label", value: { data: [], layout: { title: "Canonical figure title" } } }]
});
assert.strictEqual(
  hiddenDynamicPlotGroup.querySelectorAll(".ui2-dynamic-output-label").length,
  0,
  "opted-in dynamic Plotly outputs omit the redundant HTML item heading"
);
assert.strictEqual(
  hiddenDynamicPlotGroup.querySelector('[data-output-field-id="hidden_plot_1"]')
    ._ui2PlotlyLastFigure.layout.title,
  "Canonical figure title",
  "hiding the HTML item heading preserves the Plotly figure title"
);

const hiddenDynamicTextGroup = hooks.renderDynamicOutputGroup({
  id: "dynamic_text",
  label: "Dynamic text",
  dynamicoutput: "true",
  dynamic_item_labels: "hidden",
  idprefix: "dynamic_text",
  max: "1"
}, "text");
hooks.updateDynamicOutput(hiddenDynamicTextGroup, {
  items: [{ label: "Text item label", value: "Result" }]
});
assert.strictEqual(
  hiddenDynamicTextGroup.querySelectorAll(".ui2-dynamic-output-label").length,
  1,
  "the Plotly-only setting does not hide labels for non-plot dynamic outputs"
);

hooks.beginRuntimeOutputContext("fixture_module", "run-late-output-hosts");
hooks.applyJobEventToOutput({
  channel: "plot",
  topic: "late_plot",
  operation: "snapshot",
  payload: { data: [{ x: [0], y: [1] }], layout: { title: "Late plot" } }
});
hooks.applyJobEventToOutput({
  channel: "plot",
  topic: "late_plot",
  operation: "append",
  payload: { traces: [{ index: 0, x: [1], y: [2] }], max_points: 10 }
});
hooks.applyJobEventToOutput({
  channel: "structure",
  topic: "late_structure",
  operation: "snapshot",
  payload: { loadname: "results/run-late/reference.pdb" }
});
assert.strictEqual(
  hooks.state.pendingRuntimeOutputEvents.late_plot.length,
  2,
  "UI2 retains a Plotly initialization snapshot and following append while its native host is absent"
);
assert.strictEqual(
  hooks.state.pendingRuntimeOutputEvents.late_structure.length,
  1,
  "UI2 retains a structure initialization snapshot while its native host is absent"
);
const latePlot = createNode("div");
latePlot.dataset.outputFieldId = "late_plot";
latePlot.dataset.outputType = "plotly";
document.body.appendChild(latePlot);
const lateStructure = createNode("div");
lateStructure.dataset.outputFieldId = "late_structure";
lateStructure.dataset.outputType = "ngl";
document.body.appendChild(lateStructure);
hooks.replayPendingRuntimeOutputEvents();
assert.strictEqual(
  latePlot._ui2PlotlyLastFigure.layout.title,
  "Late plot",
  "mount replay initializes a Plotly host before applying retained append events"
);
assert.strictEqual(
  Object.keys(hooks.state.pendingRuntimeOutputEvents).length,
  0,
  "mount replay drains retained Plotly and structure events after both native hosts exist"
);
latePlot.remove();
lateStructure.remove();

hooks.state.jobEvents.reset("run-dynamic-gallery", "fixture_module");
hooks.applyRuntimePayload({
  _job_event: {
    version: 1,
    run: "run-dynamic-gallery",
    module: "fixture_module",
    sequence: 1,
    timestamp: "2026-07-12T12:00:00Z",
    channel: "plot",
    topic: "dynamic_gallery",
    operation: "snapshot",
    payload: {
      items: [{
        id: "series_one",
        label: "Series one",
        value: { data: [], layout: { title: "Series one" } }
      }, {
        id: "series_two",
        label: "Series two",
        value: { data: [], layout: { title: "Series two" } }
      }]
    }
  }
});
assert.strictEqual(dynamicPlotRow.hidden, false, "plot job events reveal dynamic plot output rows");
assert.strictEqual(
  dynamicPlotGroup.querySelectorAll(".ui2-dynamic-output-instance").length,
  2,
  "dynamic plot output groups retain two generated children instead of rendering on the group shell"
);
const retainedDynamicPlot = dynamicPlotGroup.querySelector('[data-output-field-id="series_one"]');
hooks.applyRuntimePayload({
  _job_event: {
    version: 1,
    run: "run-dynamic-gallery",
    module: "fixture_module",
    sequence: 2,
    timestamp: "2026-07-12T12:00:01Z",
    channel: "plot",
    topic: "dynamic_gallery",
    operation: "snapshot",
    payload: {
      items: [{
        id: "series_one",
        label: "Updated series one",
        value: { data: [], layout: { title: "Updated series one" } }
      }, {
        id: "series_two",
        label: "Updated series two",
        value: { data: [], layout: { title: "Updated series two" } }
      }]
    }
  }
});
assert.strictEqual(
  dynamicPlotGroup.querySelector('[data-output-field-id="series_one"]'),
  retainedDynamicPlot,
  "successive dynamic Plotly snapshots retain the existing canvas instead of recreating it"
);
hooks.applyRuntimePayload({ dynamic_gallery: { items: [] } });
assert.strictEqual(dynamicPlotRow.hidden, true, "clearing a dynamic gallery hides its output row");
assert.strictEqual(
  dynamicPlotGroup.querySelectorAll(".ui2-dynamic-output-instance").length,
  0,
  "clearing a dynamic gallery removes generated children"
);
hooks.applyRuntimePayload({
  dynamic_gallery: {
    items: [{
      id: "series_one",
      label: "Restored series one",
      value: { data: [], layout: { title: "Restored series one" } }
    }, {
      id: "series_two",
      label: "Restored series two",
      value: { data: [], layout: { title: "Restored series two" } }
    }]
  }
});
assert.strictEqual(dynamicPlotRow.hidden, false, "repopulating a dynamic gallery reveals its output row");
assert.strictEqual(
  dynamicPlotGroup.querySelectorAll(".ui2-dynamic-output-instance").length,
  2,
  "repopulating a dynamic gallery restores both generated children"
);

const rememberedPlot = createNode("div");
rememberedPlot.dataset.outputFieldId = "plotout4_stream";
rememberedPlot.dataset.outputType = "plotly";
rememberedPlot.dataset.plotFit = "pane";
rememberedPlot._ui2PlotlyLastFigure = {
  data: [{ x: [1], y: [10], type: "scatter" }],
  layout: { width: 900, height: 600, title: "Remembered" },
  config: { responsive: true }
};
hooks.rememberPlotlyAppend(rememberedPlot, [0], [[2, 3, 4]], [[20, 30, 40]], 3);
assert.deepStrictEqual(
  rememberedPlot._ui2PlotlyLastFigure.data[0].x,
  [2, 3, 4],
  "Plotly append events update the remembered snapshot used for hidden-pane recovery"
);
let refreshCount = 0;
window.Plotly.react = function(output, data, layout, config) {
  refreshCount += 1;
  output.data = data;
  output.layout = layout;
  output.config = config;
  const svg = createNode("div");
  svg.className = "svg-container";
  output.appendChild(svg);
  return output;
};
hooks.refreshPlotlyOutputIfNeeded(rememberedPlot);
assert.strictEqual(refreshCount, 1, "blank Plotly nodes can be refreshed from the remembered snapshot before resize");
assert.strictEqual(
  rememberedPlot.layout.height,
  undefined,
  "refreshed pane-fitted Plotly output keeps producer height out of the client layout"
);
assert.deepStrictEqual(
  Array.from(rememberedPlot.data[0].y),
  [20, 30, 40],
  "refreshed Plotly output uses the latest remembered appended data"
);

const futureEventStore = hooks.createJobEventStore();
futureEventStore.reset("event-run", "monomer_monte_carlo");
assert.strictEqual(
  futureEventStore.snapshot(),
  futureEventStore.snapshot(),
  "job event snapshots keep stable identity between store updates"
);
assert.strictEqual(futureEventStore.apply({
  version: 1,
  run: "event-run",
  module: "monomer_monte_carlo",
  sequence: 1,
  timestamp: "2026-07-09T12:00:00Z",
  channel: "log",
  topic: "run",
  operation: "append",
  payload: { text: "native log\\n" }
}), true, "native runtime events enter the event store");
const stableSnapshotAfterEvent = futureEventStore.snapshot();
assert.strictEqual(
  futureEventStore.snapshot(),
  stableSnapshotAfterEvent,
  "job event snapshots remain stable after an applied event"
);
assert.strictEqual(futureEventStore.apply({
  version: 1,
  run: "event-run",
  module: "monomer_monte_carlo",
  sequence: 1,
  timestamp: "2026-07-09T12:00:00Z",
  channel: "log",
  topic: "run",
  operation: "append",
  payload: { text: "native log\\n" }
}), false, "duplicate event sequences are rejected");
assert.strictEqual(futureEventStore.apply({
  version: 1,
  run: "event-run",
  module: "monomer_monte_carlo",
  sequence: 3,
  timestamp: "2026-07-09T12:00:01Z",
  channel: "plot",
  topic: "sas_stream",
  operation: "append",
  payload: { traces: [] }
}), true, "independent future plot topics share the generic event store");
assert.deepStrictEqual(
  Array.from(futureEventStore.snapshot().missingSequences),
  [2],
  "event sequence gaps are retained for replay recovery"
);

const strictEventStore = hooks.createJobEventStore();
strictEventStore.reset("new-run", "monomer_monte_carlo");
strictEventStore.apply({
  version: 1,
  run: "new-run",
  module: "monomer_monte_carlo",
  sequence: 3,
  channel: "plot",
  topic: "plotout4_stream",
  operation: "append",
  payload: { traces: [] }
});
assert.strictEqual(strictEventStore.snapshot().lastSequence, 0, "a newly submitted run buffers events that arrive before sequence one");
assert.deepStrictEqual(Array.from(strictEventStore.snapshot().pendingSequences), [3], "out-of-order new-run events remain pending");
const recoveredEvents = strictEventStore.applyMany([{
  version: 1,
  run: "new-run",
  module: "monomer_monte_carlo",
  sequence: 1,
  channel: "lifecycle",
  topic: "run",
  operation: "replace",
  payload: { state: "running" }
}, {
  version: 1,
  run: "new-run",
  module: "monomer_monte_carlo",
  sequence: 2,
  channel: "plot",
  topic: "plotout4_stream",
  operation: "snapshot",
  payload: { figure: { data: [] } }
}]);
assert.deepStrictEqual(Array.from(recoveredEvents.applied).map((event) => event.sequence), [1, 2, 3], "gap recovery releases buffered events in strict sequence order");

const reattachedEventStore = hooks.createJobEventStore();
reattachedEventStore.reset("", "monomer_monte_carlo");
reattachedEventStore.apply({
  version: 1,
  run: "old-run",
  module: "monomer_monte_carlo",
  sequence: 100,
  channel: "progress",
  topic: "run",
  operation: "snapshot",
  payload: { fraction: 0.75 }
});
assert.strictEqual(reattachedEventStore.snapshot().lastSequence, 100, "reattachment can establish a baseline from a truncated bounded journal");

hooks.state.view = { renderer: "react-workbench" };
hooks.state.moduleId = "monomer_monte_carlo";
hooks.state.jobEvents.reset("native-run", "monomer_monte_carlo");
hooks.applyRuntimePayload({
  _job_event: {
    version: 1,
    run: "native-run",
    module: "monomer_monte_carlo",
    sequence: 1,
    timestamp: "2026-07-09T12:00:00Z",
    channel: "log",
    topic: "run",
    operation: "append",
    payload: { text: "one copy\\n" }
  }
});
hooks.applyRuntimePayload({ _textarea: "one copy\\n" });
const nativeLogTopic = hooks.state.jobEvents.snapshot().channels.log.run;
assert.strictEqual(nativeLogTopic.items.length, 1, "React ignores mirrored legacy textarea text after native events arrive");
assert.strictEqual(nativeLogTopic.value, null, "mirrored textarea text does not create a second legacy log value");
const completeTextareaLog = [
  "============================================================",
  "DATA FROM RUN: Fri Jul 10 22:12:16 2026",
  "",
  "Average accepted rg2 = 65.778345",
  "",
  "Configurations and statistics saved in ./run_0/monomer_monte_carlo/ directory",
  "",
  "accepted 269 out of 500 : 53.800000 percent",
  "",
  "============================================================",
  "MONOMER MONTE CARLO IS DONE",
  "============================================================",
  ""
].join("\\n");
hooks.applyRuntimePayload({ _textarea: completeTextareaLog });
const finalNativeLogTopic = hooks.state.jobEvents.snapshot().channels.log.run;
assert.strictEqual(finalNativeLogTopic.items.length, 0, "React final textarea report replaces partial native log append items");
assert.strictEqual(finalNativeLogTopic.value, completeTextareaLog, "React accepts complete final textarea report after native events arrive");
assert.strictEqual(finalNativeLogTopic.complete, true, "React marks the final textarea report as a complete run log");

const normalized_frame = hooks.normalize_ngl_coordinate_frame({
  atom_count: 2,
  frame_id: "snapshot-7",
  label: "Snapshot 7",
  metadata: { source_step: 612 },
  coordinate_dtype: "float32",
  coordinates: [0, 1, 2, 3, 4, 5]
});
assert.strictEqual(Object.prototype.toString.call(normalized_frame.coordinates), "[object Float32Array]", "structure frames normalize to compact Float32 coordinates");
assert.strictEqual(normalized_frame.atom_count, 2, "structure frames retain their topology atom count");
assert.strictEqual(normalized_frame.frame_id, "snapshot-7", "structure frames retain a generic frame identity");
assert.strictEqual(normalized_frame.label, "Snapshot 7", "structure frames retain an optional generic label");
assert.strictEqual(normalized_frame.metadata.source_step, 612, "structure frames retain opaque producer metadata");
assert.strictEqual(normalized_frame.coordinate_dtype, "float32", "structure frames retain their coordinate dtype marker");
assert.strictEqual(normalized_frame.byte_length, 24, "structure frame telemetry records retained byte size");
assert.strictEqual(
  hooks.normalize_ngl_coordinate_frame({ atom_count: 2, coordinates: [0, 1, 2] }),
  null,
  "structure frames reject coordinate counts that do not match topology"
);

const nglCalls = [];
const frameOutput = {
  dataset: {},
  _ui2NglComponent: {
    structure: {
      atomCount: 2,
      updatePosition(coordinates) { nglCalls.push(["coordinates", Array.from(coordinates)]); }
    },
    updateRepresentations(changes) { nglCalls.push(["representations", changes]); }
  }
};
assert.strictEqual(hooks.apply_ngl_coordinate_frame(frameOutput, normalized_frame), true, "NGL accepts an in-place coordinate frame");
assert.deepStrictEqual(nglCalls[0], ["coordinates", [0, 1, 2, 3, 4, 5]], "NGL updates the existing Structure coordinates");
assert.strictEqual(JSON.stringify(nglCalls[1]), JSON.stringify(["representations", { position: true }]), "NGL updates representation positions without rebuilding topology");
assert.strictEqual(frameOutput.dataset.ngl_frame_id, "snapshot-7", "NGL records the displayed generic frame identity without recentering");
assert.strictEqual(frameOutput.dataset.ngl_frames_rendered, "1", "NGL telemetry records applied coordinate frames");
assert.strictEqual(frameOutput.dataset.ngl_coordinate_dtype, "float32", "NGL telemetry records the active coordinate dtype");
assert.strictEqual(hooks.ngl_active_frame_index(frameOutput, [normalized_frame]), 0, "NGL active-frame selection follows the last successfully rendered frame");
const rerendered_frame = hooks.normalize_ngl_coordinate_frame({
  atom_count: 2,
  frame_id: "snapshot-7",
  coordinate_dtype: "float32",
  coordinates: [6, 7, 8, 9, 10, 11]
});
assert.strictEqual(hooks.apply_ngl_coordinate_frame(frameOutput, rerendered_frame), true, "NGL can redraw a selected retained frame");
assert.strictEqual(frameOutput.dataset.ngl_frames_rendered, "1", "NGL preview coverage counts distinct frame identities instead of redraws");

const mismatch_output = {
  dataset: {},
  _ui2NglComponent: {
    structure: {
      atomCount: 3,
      updatePosition() { throw new Error("mismatched coordinates must not render"); }
    }
  }
};
assert.strictEqual(
  hooks.apply_ngl_coordinate_frame(mismatch_output, normalized_frame),
  false,
  "NGL rejects a frame whose atom count differs from the loaded topology"
);
assert.strictEqual(mismatch_output.dataset.ngl_frames_invalid, "1", "atom-count mismatch increments invalid-frame telemetry");
assert.strictEqual(mismatch_output.dataset.ngl_last_dropped_reason, "atom_count_mismatch", "atom-count mismatch is explained without failing the job");

const failed_render_output = {
  dataset: {},
  _ui2NglComponent: {
    structure: {
      atomCount: 2,
      updatePosition() { throw new Error("viewer unavailable"); }
    }
  }
};
assert.strictEqual(
  hooks.apply_ngl_coordinate_frame(failed_render_output, normalized_frame),
  false,
  "NGL rendering failure is contained as a preview failure"
);
assert.strictEqual(failed_render_output.dataset.ngl_frames_invalid, "1", "rendering failure increments invalid-frame telemetry");
assert.strictEqual(failed_render_output.dataset.ngl_last_dropped_reason, "render_error", "rendering failure is explained without failing the job");

const scheduledFrames = [];
window.requestAnimationFrame = (callback) => { scheduledFrames.push(callback); };
nglCalls.length = 0;
hooks.queue_ngl_coordinate_frame(frameOutput, { atom_count: 2, frame_id: "snapshot-8", coordinates: [1, 1, 1, 2, 2, 2] });
hooks.queue_ngl_coordinate_frame(frameOutput, { atom_count: 2, frame_id: "snapshot-9", coordinates: [3, 3, 3, 4, 4, 4] });
assert.strictEqual(frameOutput._ui2_ngl_frames.length, 2, "queued structure frames are retained for post-run NGL review");
assert.strictEqual(scheduledFrames.length, 1, "rapid structure frames coalesce into one animation-frame render");
scheduledFrames.shift()();
assert.deepStrictEqual(nglCalls[0], ["coordinates", [3, 3, 3, 4, 4, 4]], "coalescing renders the newest available structure frame");
assert.strictEqual(frameOutput.dataset.ngl_frame_id, "snapshot-9", "coalescing skips stale previews but retains the latest frame identity");
assert.strictEqual(frameOutput.dataset.ngl_frames_received, "2", "NGL telemetry records queued coordinate frames");
assert.strictEqual(frameOutput.dataset.ngl_frames_retained, "2", "NGL telemetry records retained coordinate frames");
assert.strictEqual(frameOutput.dataset.ngl_frames_dropped, "1", "NGL telemetry records a coalesced stale render");
assert.strictEqual(frameOutput.dataset.ngl_last_dropped_reason, "stale_frame", "NGL telemetry explains stale-frame coalescing");
const refreshStart = nglCalls.length;
assert.strictEqual(hooks.refreshNglOutputFrame(frameOutput), true, "NGL refresh reapplies the active retained frame after tab or panel resize");
assert.deepStrictEqual(nglCalls[refreshStart], ["coordinates", [3, 3, 3, 4, 4, 4]], "NGL resize refresh keeps the visible structure on the active streamed frame");
frameOutput._ui2_ngl_frame_history_max_bytes = 24 * 10;
for (let i = 0; i < 12; i += 1) {
  hooks.queue_ngl_coordinate_frame(frameOutput, { atom_count: 2, frame_id: "snapshot-" + (20 + i), coordinates: [i, i, i, i + 1, i + 1, i + 1] });
}
assert.strictEqual(frameOutput._ui2_ngl_frames.length, 10, "UI2 trims retained NGL frames when the memory budget is reached");
assert.strictEqual(frameOutput.dataset.ngl_frames_dropped, "16", "NGL telemetry records stale-render and memory-budget frame drops");
assert.strictEqual(frameOutput.dataset.ngl_bytes_retained, String(24 * 10), "NGL telemetry records retained coordinate bytes");
frameOutput._ui2_ngl_frame_history_max_bytes = 1;
hooks.queue_ngl_coordinate_frame(frameOutput, { atom_count: 2, frame_id: "snapshot-99", coordinates: [9, 9, 9, 10, 10, 10] });
assert.strictEqual(frameOutput._ui2_ngl_frames.length, 1, "UI2 keeps only the latest NGL frame when the memory budget is tiny");
assert.strictEqual(frameOutput._ui2_ngl_frames[0].frame_id, "snapshot-99", "UI2 does not preserve the old ten-frame experiment under memory pressure");

hooks.state.module = {
  fields: [
    { role: "input", id: "workflow_choice", type: "listbox", default: "prepare" },
    { role: "input", id: "preparation_note", type: "text", default: "declared default" },
    { role: "output", id: "result", type: "textarea", default: "ignored" }
  ]
};
assert.strictEqual(
  JSON.stringify(hooks.defaultInputPayload()),
  JSON.stringify({ workflow_choice: "prepare", preparation_note: "declared default" }),
  "UI2 exposes declared input defaults before a React workbench mounts native controls"
);

const workbenchFrames = [];
window.requestAnimationFrame = (callback) => { workbenchFrames.push(callback); return workbenchFrames.length; };
window.cancelAnimationFrame = () => {};
hooks.state.values = { utility: "pdb", task: "renumber" };
hooks.setReactWorkbenchRootForTest({});
const mountedValueSnapshots = [];
hooks.scheduleReactWorkbenchSync((values) => mountedValueSnapshots.push(values));
hooks.scheduleReactWorkbenchSync((values) => mountedValueSnapshots.push(values));
assert.strictEqual(workbenchFrames.length, 1, "React input groups coalesce first-mount value publication into one animation frame");
workbenchFrames.shift()();
assert.strictEqual(mountedValueSnapshots.length, 2, "each mounted React input group receives one canonical value callback");
assert.deepStrictEqual(
  mountedValueSnapshots[0],
  mountedValueSnapshots[1],
  "coalesced React input groups receive the same canonical native value snapshot after synchronization"
);
hooks.scheduleReactWorkbenchSync((values) => mountedValueSnapshots.push(values));
hooks.unmountReactWorkbench();
workbenchFrames.shift()();
assert.strictEqual(
  mountedValueSnapshots.length,
  2,
  "unmount discards pending React input-group callbacks instead of publishing stale values"
);

const scenario = {
  id: "basic_documented_example",
  verification: {
    schema_version: 1,
    checks: [
      { id: "completed", kind: "job_status", equals: "complete" },
      { id: "report", kind: "output_present", output_id: "interpolated_file" },
      { id: "plot", kind: "output_nonempty", output_id: "lineplot" }
    ]
  }
};
assert.strictEqual(
  hooks.validTestScenarioCatalog({ schema_version: 1, module_id: "data_interpolation", scenarios: [{ ...scenario, label: "Basic", inputs: { run_name: "example" } }] }, "data_interpolation"),
  true,
  "UI2 accepts a declarative scenario catalog with allowed verification checks"
);
assert.strictEqual(
  hooks.validTestScenarioCatalog({ schema_version: 1, module_id: "data_interpolation", scenarios: [{ ...scenario, id: "bad id", label: "Bad", inputs: {} }] }, "data_interpolation"),
  false,
  "UI2 rejects unsafe scenario identifiers"
);
const fileScenario = {
  ...scenario,
  label: "File workflow",
  inputs: { run_label: "scenario_loaded" },
  files: {
    sample_file: {
      asset_id: "sample_text",
      filename: "sample.txt",
      size: 22,
      sha256: "907729515e50a0bef905abcf2188f2fd9e0ae14734f2dd4eb8ae7b9656b686dc"
    }
  }
};
assert.strictEqual(
  hooks.validTestScenarioCatalog({ schema_version: 1, module_id: "scenario_file_workflow", scenarios: [fileScenario] }, "scenario_file_workflow"),
  true,
  "UI2 accepts a generic scenario file declaration with bounded integrity metadata"
);
assert.strictEqual(
  hooks.validTestScenarioCatalog({ schema_version: 1, module_id: "scenario_file_workflow", scenarios: [{ ...fileScenario, files: { sample_file: { ...fileScenario.files.sample_file, filename: "../sample.txt" } } }] }, "scenario_file_workflow"),
  false,
  "UI2 rejects a scenario filename that could address outside its logical asset directory"
);
const repeatedFileDeclarations = [
  fileScenario.files.sample_file,
  {
    asset_id: "sample_text",
    filename: "sample_second.txt",
    size: 21,
    sha256: "28cc2e2a48256622f3b62b5588500ee9f9b710b60c2600a0c357942e2f844924"
  }
];
const schemaTwoScenario = {
  ...fileScenario,
  id: "repeated_text_assets",
  expected_outcome: "job_completed",
  inputs: {
    run_label: "repeated_scenario_loaded",
    sample_count: 2,
    sample_labels: ["scenario_first", "scenario_second"]
  },
  files: { sample_files: repeatedFileDeclarations }
};
assert.strictEqual(
  hooks.validTestScenarioCatalog({ schema_version: 2, catalog_revision: "fixture-2", module_id: "scenario_file_workflow", scenarios: [schemaTwoScenario] }, "scenario_file_workflow"),
  true,
  "UI2 accepts schema 2 ordered repeated file declarations"
);
assert.strictEqual(
  hooks.validTestScenarioCatalog({ schema_version: 2, module_id: "scenario_file_workflow", scenarios: [schemaTwoScenario] }, "scenario_file_workflow"),
  false,
  "UI2 requires a stable catalog revision for schema 2"
);
assert.strictEqual(
  hooks.validTestScenarioCatalog({ schema_version: 1, module_id: "scenario_file_workflow", scenarios: [schemaTwoScenario] }, "scenario_file_workflow"),
  false,
  "schema 1 remains limited to its original single-file declaration"
);
hooks.state.module = {
  fields: [
    { id: "run_name", type: "text", default: "ordinary_default" },
    { id: "izero", type: "float", default: 0.019 },
    { id: "advanced", type: "checkbox", checked: false },
    { id: "q_values", type: "integer", default: [21, 31] }
  ]
};
hooks.state.testScenarios = {
  available: true,
  loading: false,
  catalog: {
    schema_version: 1,
    module_id: "neutral_scenario_module",
    scenarios: [{
      id: "restored_documented_example",
      label: "Restored documented example",
      inputs: {
        run_name: "documented_example",
        izero: 0.04,
        advanced: false,
        q_values: [21, 31]
      }
    }]
  },
  selectedId: "",
  verification: { state: "not_run", checks: [] }
};
hooks.selectTestScenarioForInputs({
  run_name: "documented_example",
  izero: "0.04",
  q_values: ["21", "31"]
});
assert.strictEqual(
  hooks.state.testScenarios.selectedId,
  "restored_documented_example",
  "reattachment recovers scenario identity across canonical text, numeric, omitted default checkbox, and repeated values"
);
hooks.state.testScenarios.selectedId = "";
hooks.selectTestScenarioForInputs({
  run_name: "different_example",
  izero: "0.04",
  advanced: false,
  q_values: ["21", "31"]
});
assert.strictEqual(
  hooks.state.testScenarios.selectedId,
  "",
  "reattachment does not select a scenario when an ordinary input differs"
);
hooks.state.testScenarios.catalog.catalog_revision = "fixture-2";
hooks.selectTestScenarioForInputs({
  _ui2_test_scenario_id: "restored_documented_example",
  _ui2_test_scenario_catalog_revision: "fixture-2",
  run_name: "values_no_longer_need_to_infer_identity"
});
assert.strictEqual(
  hooks.state.testScenarios.selectedId,
  "restored_documented_example",
  "reattachment prefers persisted scenario identity over ambiguous ordinary values"
);
hooks.state.testScenarios.selectedId = "";
hooks.selectTestScenarioForInputs({
  _ui2_test_scenario_id: "restored_documented_example",
  _ui2_test_scenario_catalog_revision: "older-revision"
});
assert.strictEqual(
  hooks.state.testScenarios.selectedId,
  "",
  "reattachment does not apply persisted identity from a different catalog revision"
);
assert.strictEqual(
  hooks.evaluateTestScenarioVerification(scenario, "running", { interpolated_file: "result" }).state,
  "running",
  "verification remains running until a terminal result is durable"
);
assert.strictEqual(
  hooks.evaluateTestScenarioVerification(scenario, "complete", { interpolated_file: "result", lineplot: { items: [{ value: 1 }] } }).state,
  "passed",
  "verification passes from durable final output values"
);
assert.strictEqual(
  hooks.evaluateTestScenarioVerification(scenario, "complete", { interpolated_file: "result", lineplot: { items: [] } }).state,
  "failed",
  "verification reports an absent required final output without fabricating data"
);
assert.strictEqual(
  hooks.evaluateTestScenarioVerification({ ...scenario, expected_outcome: "job_completed" }, "complete", { interpolated_file: "result", lineplot: { items: [{ value: 1 }] } }).state,
  "passed",
  "schema 2 expected completion is checked alongside durable outputs"
);
assert.strictEqual(
  hooks.evaluateTestScenarioVerification({ expected_outcome: "job_failed" }, "failed", {}).state,
  "passed",
  "an expected terminal job failure can pass without executable catalog logic"
);
assert.strictEqual(
  hooks.evaluateTestScenarioVerification({ expected_outcome: "load_only" }, "", {}).state,
  "passed",
  "a successful load-only scenario does not require job submission"
);
const scenarioSnapshotBefore = hooks.testScenarioSnapshot();
const scenarioSnapshotRepeated = hooks.testScenarioSnapshot();
assert.strictEqual(
  scenarioSnapshotBefore,
  scenarioSnapshotRepeated,
  "test-scenario snapshot identity remains stable between reads for React subscriptions"
);
let scenarioNotifications = 0;
const unsubscribeTestScenarios = hooks.subscribeTestScenarios(() => { scenarioNotifications += 1; });
assert.strictEqual(
  scenarioNotifications,
  0,
  "registering a test-scenario subscriber does not publish a synthetic state change"
);
hooks.clearTestScenarios();
assert.strictEqual(scenarioNotifications, 1, "clearing test scenarios publishes exactly one state transition");
assert.notStrictEqual(
  hooks.testScenarioSnapshot(),
  scenarioSnapshotBefore,
  "test-scenario snapshot identity changes after a real state transition"
);
unsubscribeTestScenarios();

async function verifyScenarioFileHydration() {
  document.body.children = [];
  document.querySelectorAll = function(selector) {
    return [...querySelectorAllFrom(this.body, selector), ...querySelectorAllFrom(this.head, selector)];
  };
  const form = createNode("form");
  form.id = "ui2-form";
  const runLabel = createNode("input");
  runLabel.type = "text";
  runLabel.dataset.fieldId = "run_label";
  runLabel.value = "keep_until_verified";
  const fileDisplay = createNode("input");
  fileDisplay.type = "text";
  fileDisplay.dataset.fieldId = "sample_file";
  fileDisplay.value = "old.txt";
  const filePicker = createNode("input");
  filePicker.type = "file";
  filePicker.className = "ui2-native-file";
  filePicker.dataset.fieldId = "sample_file";
  filePicker.files = [{ name: "old.txt" }];
  let pickerChangeEvents = 0;
  filePicker.dispatchEvent = () => {
    pickerChangeEvents += 1;
    fileDisplay.value = filePicker.files[0]?.name || "";
  };
  form.append(runLabel, fileDisplay, filePicker);
  document.body.appendChild(form);
  assert.strictEqual(document.querySelectorAll('[data-field-id="run_label"]').length, 1, "scenario test form exposes its ordinary input to UI2 selectors");
  hooks.state.moduleId = "scenario_file_workflow";
  hooks.state.view = {};
  hooks.state.module = {
    fields: [
      { id: "run_label", type: "text", default: "ordinary_default" },
      { id: "sample_file", type: "file", default: "" }
    ]
  };
  hooks.state.values = { run_label: "keep_until_verified", sample_file: "old.txt" };
  const scenarioWithFile = {
    ...fileScenario,
    id: "local_text_asset",
    verification: undefined
  };
  hooks.state.testScenarios = {
    available: true,
    loading: false,
    catalog: { schema_version: 1, module_id: "scenario_file_workflow", scenarios: [scenarioWithFile] },
    selectedId: "",
    verification: { state: "not_run", checks: [] }
  };

  const savedSubtle = window.crypto.subtle;
  window.crypto.subtle = undefined;
  const fallbackBytes = Uint8Array.from(Buffer.from("neutral scenario file\\n", "utf8"));
  assert.strictEqual(
    await hooks.sha256Hex(fallbackBytes.buffer),
    "907729515e50a0bef905abcf2188f2fd9e0ae14734f2dd4eb8ae7b9656b686dc",
    "scenario integrity retains SHA-256 verification when WebCrypto is unavailable"
  );
  window.crypto.subtle = savedSubtle;

  let replacementPrompts = 0;
  window.confirm = () => { replacementPrompts += 1; return false; };
  hooks.state.testScenarioUserEdited = true;
  const cancelled = await hooks.applyTestScenario("local_text_asset", form);
  assert.strictEqual(cancelled.ok, false, "a real user edit keeps the scenario replacement confirmation");
  assert.strictEqual(cancelled.error, "Scenario load cancelled.", "declining replacement preserves the edited form");
  assert.strictEqual(replacementPrompts, 1, "an edited form receives exactly one replacement confirmation");
  hooks.state.testScenarioUserEdited = false;

  scenarioWithFile.files.sample_file.sha256 = "0".repeat(64);
  const rejected = await hooks.applyTestScenario("local_text_asset", form);
  assert.strictEqual(rejected.ok, false, "scenario hydration rejects bytes that fail browser integrity verification");
  assert.strictEqual(replacementPrompts, 1, "renderer-normalized values do not prompt on a pristine form");
  assert.strictEqual(runLabel.value, "keep_until_verified", "failed file verification leaves ordinary inputs unchanged");
  assert.strictEqual(filePicker.files[0].name, "old.txt", "failed file verification leaves the prior file selection unchanged");

  scenarioWithFile.files.sample_file.sha256 = "907729515e50a0bef905abcf2188f2fd9e0ae14734f2dd4eb8ae7b9656b686dc";
  const scenarioFrames = [];
  window.requestAnimationFrame = (callback) => { scenarioFrames.push(callback); return scenarioFrames.length; };
  const scenarioLoad = hooks.applyTestScenario("local_text_asset", form);
  await new Promise((resolve) => setImmediate(resolve));
  assert.strictEqual(scenarioFrames.length, 1, "scenario hydration waits for the renderer state-update boundary before attaching files");
  scenarioFrames.shift()();
  const loaded = await scenarioLoad;
  assert.strictEqual(loaded.ok, true, "scenario hydration accepts bytes with matching size and sha256");
  assert.strictEqual(hooks.state.testScenarioUserEdited, false, "successful scenario hydration resets the user-edit boundary");
  assert.strictEqual(runLabel.value, "scenario_loaded", "verified scenario values replace prior ordinary inputs");
  assert.strictEqual(filePicker.files[0].name, "sample.txt", "verified scenario asset initially attaches to the normal native file control");
  assert.strictEqual(pickerChangeEvents, 0, "scenario attachment does not bubble a file-change event into the React form");
  assert.strictEqual(scenarioFrames.length, 1, "successful scenario hydration schedules a post-return file-ownership check");
  filePicker.remove();
  const activeFilePicker = createNode("input");
  activeFilePicker.type = "file";
  activeFilePicker.className = "ui2-native-file";
  activeFilePicker.dataset.fieldId = "sample_file";
  activeFilePicker.files = [];
  activeFilePicker.dispatchEvent = () => {
    pickerChangeEvents += 1;
    fileDisplay.value = activeFilePicker.files[0]?.name || "";
  };
  form.appendChild(activeFilePicker);
  scenarioFrames.shift()();
  assert.strictEqual(activeFilePicker.files[0].name, "sample.txt", "verified scenario asset attaches to the live native file control after renderer reconciliation");
  assert.strictEqual(scenarioFrames.length, 1, "scenario hydration retains one bounded ownership check for a late conditional React render");
  activeFilePicker.remove();
  const lateFilePicker = createNode("input");
  lateFilePicker.type = "file";
  lateFilePicker.className = "ui2-native-file";
  lateFilePicker.dataset.fieldId = "sample_file";
  lateFilePicker.files = [];
  lateFilePicker.dispatchEvent = () => {
    pickerChangeEvents += 1;
    fileDisplay.value = lateFilePicker.files[0]?.name || "";
  };
  form.appendChild(lateFilePicker);
  scenarioFrames.shift()();
  assert.strictEqual(lateFilePicker.files[0].name, "sample.txt", "verified scenario asset survives a file-field remount after the first ownership check");
  assert.strictEqual(scenarioFrames.length, 0, "bounded frame restoration completes without continuous polling");
  lateFilePicker.remove();
  const remountedFileControl = hooks.renderFileControl({ id: "sample_file", type: "lrfile", required: "true" });
  const remountedFileDisplay = remountedFileControl.querySelector(".ui2-file-picker input");
  const remountedFilePicker = remountedFileControl.querySelector(".ui2-native-file");
  form.appendChild(remountedFileControl);
  assert.strictEqual(remountedFilePicker.files[0].name, "sample.txt", "a renderer-created native control initializes from its retained verified scenario file");
  assert.strictEqual(remountedFilePicker.dataset.testScenarioFilename, "sample.txt", "a retained scenario assignment is distinguished from the next real user file choice");
  assert.strictEqual(remountedFileDisplay.value, "sample.txt", "a renderer-created file display initializes from the retained scenario filename");
  assert.strictEqual(pickerChangeEvents, 0, "post-render restoration also avoids the React file-change loop");
  assert.strictEqual(fileDisplay.value, "sample.txt", "normal file-change handling publishes the attached filename");
  remountedFilePicker.files = [];
  const scenarioSubmitData = hooks.buildSubmitFormData(form, "scenario-file-test-uuid");
  assert.deepStrictEqual(
    scenarioSubmitData.get("sample_file"),
    ["sample.txt"],
    "UI2 multipart submission includes the verified scenario file even when the renderer-owned picker is empty"
  );
  assert.strictEqual(scenarioSubmitData.get("_ui2_test_scenario_id"), "local_text_asset", "scenario submission persists the selected scenario id");
  assert.strictEqual(scenarioSubmitData.get("_ui2_test_scenario_catalog_revision"), "", "legacy schema 1 submission persists an explicit empty revision");
  runLabel.value = "manual_edit";
  hooks.syncValues(form);
  assert.strictEqual(hooks.state.testScenarios.selectedId, "local_text_asset", "internal synchronization does not misclassify renderer activity as a user edit");
  hooks.recordTestScenarioUserEdit(form);
  assert.strictEqual(hooks.state.testScenarioUserEdited, true, "a real edit is remembered for later scenario replacement protection");
  assert.strictEqual(hooks.state.testScenarios.selectedId, "", "editing an ordinary scenario input clears scenario identity before another submission");
  assert.strictEqual(hooks.buildSubmitFormData(form, "edited-scenario-test-uuid").get("_ui2_test_scenario_id"), undefined, "an edited run does not retain scenario verification metadata");
  hooks.state.testScenarios.selectedId = "local_text_asset";
  hooks.resetModuleForm(form);
  assert.strictEqual(hooks.state.testScenarios.selectedId, "", "resetting inputs clears the selected scenario identity");
  assert.strictEqual(remountedFilePicker.dataset.testScenarioFilename, undefined, "reset clears the scenario file marker");
  assert.strictEqual(hooks.state.testScenarioUserEdited, false, "resetting inputs clears the user-edit boundary");
  form.remove();

  const repeatedForm = createNode("form");
  repeatedForm.id = "ui2-form";
  const repeatedRunLabel = createNode("input");
  repeatedRunLabel.type = "text";
  repeatedRunLabel.dataset.fieldId = "run_label";
  repeatedRunLabel.value = "ordinary_default";
  const sampleCount = createNode("input");
  sampleCount.type = "number";
  sampleCount.dataset.fieldId = "sample_count";
  sampleCount.value = "1";
  repeatedForm.append(repeatedRunLabel, sampleCount);
  const repeatedPickers = [];
  let repeatedLabels = [];
  const appendRepeatedLabel = (row) => {
    const label = createNode("input");
    label.type = "text";
    label.dataset.fieldId = "sample_labels";
    label.dataset.repeatTableField = "sample_labels";
    label.dataset.repeatTableIndex = String(row);
    label.value = "renderer_default";
    repeatedLabels[row] = label;
    repeatedForm.appendChild(label);
  };
  const appendRepeatedRow = (row) => {
    const display = createNode("input");
    display.type = "text";
    display.dataset.fieldId = "sample_files";
    display.dataset.repeatTableField = "sample_files";
    display.dataset.repeatTableIndex = String(row);
    const picker = createNode("input");
    picker.type = "file";
    picker.className = "ui2-native-file";
    picker.dataset.fieldId = "sample_files";
    picker.dataset.repeatTableIndex = String(row);
    picker.files = [];
    repeatedPickers[row] = picker;
    repeatedForm.append(display, picker);
  };
  appendRepeatedLabel(0);
  appendRepeatedRow(0);
  assert.strictEqual(
    hooks.attachTestScenarioFile(
      repeatedForm, "sample_files", { name: "deferred.txt" }, 1,
      { deferMissingRepeated: true }
    ),
    false,
    "an opted-in missing repeated row can be deferred until renderer expansion"
  );
  assert.throws(
    () => hooks.attachTestScenarioFile(
      repeatedForm, "sample_file", { name: "missing.txt" }, null,
      { deferMissingRepeated: true }
    ),
    /Scenario file target sample_file is unavailable/,
    "a missing non-repeated file target remains an immediate error"
  );
  document.body.appendChild(repeatedForm);
  hooks.state.module = {
    fields: [
      { id: "run_label", type: "text", default: "ordinary_default" },
      { id: "sample_count", type: "integer", default: 2, repeater: true },
      { id: "sample_labels", type: "text", default: "renderer_default", repeat: "sample_count" },
      { id: "sample_files", type: "lrfile", repeat: "sample_count" }
    ]
  };
  hooks.state.values = {
    run_label: "ordinary_default",
    sample_count: "1",
    sample_labels: ["renderer_default"],
    sample_files: [""]
  };
  hooks.state.testScenarios = {
    available: true,
    loading: false,
    catalog: { schema_version: 2, catalog_revision: "fixture-2", module_id: "scenario_file_workflow", scenarios: [schemaTwoScenario] },
    selectedId: "",
    verification: { state: "not_run", checks: [] }
  };
  hooks.state.testScenarioUserEdited = false;
  const repeatedLoad = hooks.applyTestScenario("repeated_text_assets", repeatedForm);
  await new Promise((resolve) => setImmediate(resolve));
  assert.strictEqual(scenarioFrames.length, 1, "repeated scenario hydration waits for the renderer boundary once");
  repeatedLabels[0].remove();
  repeatedLabels = [];
  appendRepeatedLabel(0);
  appendRepeatedLabel(1);
  scenarioFrames.shift()();
  const repeatedLoaded = await repeatedLoad;
  assert.strictEqual(repeatedLoaded.ok, true, "repeated scenario hydration can defer a row that the renderer has not created yet");
  assert.deepStrictEqual(
    repeatedLabels.map((control) => control.value),
    ["scenario_first", "scenario_second"],
    "scenario hydration reapplies ordinary repeated values after a controller-driven renderer remount"
  );
  assert.strictEqual(repeatedPickers[0].files[0].name, "sample.txt", "first scenario file attaches to repeated row one");
  assert.strictEqual(scenarioFrames.length, 1, "expanding repeated-file hydration schedules a bounded post-return ownership check");
  repeatedLabels.forEach((control) => control.remove());
  repeatedLabels = [];
  appendRepeatedLabel(0);
  appendRepeatedLabel(1);
  assert.deepStrictEqual(
    repeatedLabels.map((control) => control.value),
    ["renderer_default", "renderer_default"],
    "a post-return React remount begins with module defaults"
  );
  appendRepeatedRow(1);
  scenarioFrames.shift()();
  assert.deepStrictEqual(
    repeatedLabels.map((control) => control.value),
    ["scenario_first", "scenario_second"],
    "bounded post-return reconciliation restores ordinary scenario values after a late remount"
  );
  assert.strictEqual(repeatedPickers[1].files[0].name, "sample_second.txt", "verified scenario file attaches after the renderer creates repeated row two");
  assert.strictEqual(scenarioFrames.length, 1, "expanding repeated-file hydration retains one final bounded ownership check");
  scenarioFrames.shift()();
  assert.strictEqual(scenarioFrames.length, 0, "expanding repeated-file hydration completes without continuous polling");
  assert.strictEqual(repeatedPickers[1].files[0].name, "sample_second.txt", "second scenario file attaches to repeated row two");
  repeatedPickers[1].files = [];
  const repeatedSubmitData = hooks.buildSubmitFormData(repeatedForm, "repeated-scenario-test-uuid");
  assert.deepStrictEqual(repeatedSubmitData.get("sample_count-sample_files-0"), ["sample.txt"], "repeated row one uses the normal row-specific submit id");
  assert.deepStrictEqual(repeatedSubmitData.get("sample_count-sample_files-1"), ["sample_second.txt"], "core-owned fallback preserves an emptied repeated row independently");
  assert.strictEqual(repeatedSubmitData.get("_ui2_test_scenario_catalog_revision"), "fixture-2", "schema 2 submission persists the catalog revision");
  repeatedForm.remove();
}

function verifyFinalResponseTiming() {
  const saved = { view: hooks.state.view, moduleId: hooks.state.moduleId, module: hooks.state.module };
  const moduleId = "neutral_results";
  hooks.state.moduleId = moduleId;
  hooks.state.module = { fields: [] };
  hooks.state.view = { renderer: "react-workbench" };
  const store = hooks.state.jobEvents;
  const ready = () => store.snapshot().finalResponseApplied;
  for (const order of [["progress", "lifecycle"], ["lifecycle", "progress"]]) {
    const run = "run-" + order[0];
    const token = hooks.beginJobOutputContext(moduleId, run);
    assert.strictEqual(ready(), false, "new job resets previous response");
    order.forEach((channel, index) => {
      hooks.applyRuntimePayload({ _job_event: {
        version: 1, run, module: moduleId, sequence: index + 1, channel, topic: "run",
        operation: channel === "progress" ? "snapshot" : "complete",
        payload: channel === "progress" ? { fraction: 1 } : { state: "completed" }
      } }, token);
      assert.strictEqual(store.snapshot().lastSequence, index + 1);
      assert.strictEqual(ready(), false, "live progress and terminal events cannot publish success");
    });
    hooks.applyRuntimePayload({ _status: "complete" }, token);
    assert.strictEqual(ready(), false, "socket completion is not the results response");
    hooks.applyJobResponse({ _status: "running", preview: "partial" }, token);
    assert.strictEqual(ready(), false, "a preview from a running poll cannot release the cue");
    const seen = [];
    const unsubscribe = store.subscribe(s => {
      if (s.finalResponseApplied) seen.push(hooks.state.runtimeOutputs.result);
    });
    hooks.applyJobResponse({ _status: "complete", result: "final" }, token);
    unsubscribe();
    assert.deepStrictEqual(seen, ["final"], "publish success only after applying the output");
    const attached = hooks.beginJobOutputContext(moduleId, run);
    hooks.applyJobResponse({ _status: "complete", result: "stale" }, token);
    assert.strictEqual(ready(), false, "prior response for the same job cannot finish reattachment");
    assert.strictEqual(hooks.state.runtimeOutputs.result, undefined);
    hooks.applyJobResponse({ result: "saved", _status: "finished" }, attached);
    assert.strictEqual(ready(), true, "saved job accepts its own final response");
  }
  const run = "volume-run";
  const volume = { id: "model", type: "ngl", viewer: { capabilities: { volume: true } } };
  const token = hooks.beginJobOutputContext(moduleId, run);
  hooks.startLiveDensity([volume]);
  assert.strictEqual(hooks.waitingForLiveDensity(), false, "static volumes need no live subscription");
  volume.viewer.capabilities.trajectory = true;
  hooks.startLiveDensity([volume]);
  const cube = { loadname: "results/last.cube", preview_type: "density" };
  const event = { version: 1, run, module: moduleId, sequence: 12, topic: "model",
    operation: "snapshot", channel: "structure", replay: false, payload: cube };
  const deliver = (changes) => hooks.handleWebSocketMessage(run, {
    _job_event: Object.assign({}, event, changes), result: "late"
  });
  hooks.applyJobResponse({ _status: "complete", result: "saved" }, token);
  assert.ok(hooks.waitingForLiveDensity(), "poll completion leaves the live volume pending");
  const entry = hooks.state.runtimeOutputContext.liveDensity.get("model");
  deliver({run: "different"});
  deliver({module: "different"});
  deliver({replay: true});
  assert.strictEqual(entry.sequence, 0, "only this run's non-replayable snapshots qualify");
  deliver({});
  deliver({sequence: 9, payload: {preview_type: "density", loadname: "old.cube"}});
  assert.strictEqual(entry.density.loadname, cube.loadname, "out-of-order density cannot regress");
  deliver({sequence: 18, payload: {structure: {loadname: "trajectory.pdb"}, density: cube}});
  assert.strictEqual(hooks.waitingForLiveDensity(), false, "combined snapshot finishes the preview");
  assert.strictEqual(hooks.state.runtimeOutputs.result, "saved", "late events cannot overwrite results");
  hooks.beginJobOutputContext(moduleId, run);
  assert.strictEqual(hooks.state.runtimeOutputContext.liveDensity, undefined, "reopening the same job drops live density");
  const pendingViewer = {};
  hooks.renderNglDensityUpdate(pendingViewer, cube);
  assert.strictEqual(pendingViewer._ui2_ngl_density_payload.loadname, cube.loadname,
    "density survives a viewer still loading its structure");
  const immediate = hooks.beginJobOutputContext(moduleId, "immediate");
  hooks.applyJobResponse({ _status: "completed" }, immediate);
  assert.strictEqual(ready(), true, "an immediate successful response needs no optional output");
  const changed = hooks.beginJobOutputContext("another_module", "other-job");
  hooks.applyJobResponse({ _status: "complete" }, immediate);
  assert.strictEqual(ready(), false, "module change rejects stale success");
  hooks.applyJobResponse({ _status: "failed" }, changed);
  assert.strictEqual(ready(), false);
  assert.strictEqual(store.snapshot().lifecycle.state, "failed");
  for (const state of ["failed", "cancelled"]) {
    const token = hooks.beginJobOutputContext(moduleId, state);
    hooks.applyRuntimePayload({ _job_event: {
      version: 1, run: state, module: moduleId, sequence: 1, channel: "lifecycle",
      topic: "run", operation: "complete", payload: { state }
    } }, token);
    hooks.applyJobResponse({ _status: "complete" }, token);
    assert.strictEqual(store.snapshot().lifecycle.state, state);
    assert.strictEqual(ready(), false, "a successful outer command cannot mask " + state);
  }
  hooks.state.view = {};
  const native = hooks.beginJobOutputContext(moduleId, "native");
  hooks.applyJobResponse({ _status: "complete", result: "native" }, native);
  assert.strictEqual(ready(), false, "native view keeps the legacy lifecycle");
  assert.strictEqual(store.snapshot().lifecycle.state, "complete");
  assert.strictEqual(hooks.state.runtimeOutputs.result, "native");
  Object.assign(hooks.state, saved);
  store.reset();
}

async function verifyToolSubmissionGuards() {
  const saved={module:hooks.state.module,view:hooks.state.view,moduleId:hooks.state.moduleId,
    session:hooks.state.session,toolJobs:hooks.state.toolJobs};
  hooks.state.moduleId="neutral_live_tool";
  hooks.state.module={executable:"neutral_live_tool",fields:[]};
  hooks.state.view={layout:"tool",tool:{stopLabel:"Stop"}};
  hooks.state.session={logon:"fixture_admin"};
  hooks.state.toolJobs={neutral_live_tool:{uuid:"owned-job",logon:"fixture_admin"}};
  const form=createNode("form");
  const alreadyRunning=await hooks.submitModule(form);
  assert.strictEqual(alreadyRunning.ok,false);
  assert.strictEqual(alreadyRunning.error,"This tool is already running.","existing owned tool blocks duplicate starts before any request");
  hooks.state.toolJobs={};form.dataset.submitting="true";
  const pending=await hooks.submitModule(form);
  assert.strictEqual(pending.ok,false,"pending submission blocks duplicate starts before any request");
  Object.assign(hooks.state,saved);
}

await new Promise(setImmediate);
context.fetch = async (url) => ({
  ok: true,
  status: 200,
  async arrayBuffer() {
    const content = String(url).includes("row=1") ? "second scenario file\\n" : "neutral scenario file\\n";
    const bytes = Uint8Array.from(Buffer.from(content, "utf8"));
    return bytes.buffer;
  }
});
await verifyInstalledVersionRefresh();
await verifyToolSubmissionGuards();
await verifyScenarioFileHydration();
}

runRuntimeChecks().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
JS
close $fh;

my $node = $ENV{NODE} || 'node';
my $output = `$node "$script" 2>&1`;
my $status = $? >> 8;
diag($output) if $ENV{UI2_MODULE_AUDIT_ROOT} && length $output;

is( $status, 0, 'ui2 runtime helper behavior passes executable checks' )
    or diag($output);

done_testing();
