#!/usr/local/bin/php
<?php

if ( $argv[ 1 ][ 0 ] == '@' ) {
    $_REQUEST = json_decode( file_get_contents( substr( $argv[ 1 ], 1 ) ), true );
} else {
    $_REQUEST = json_decode( $argv[ 1 ], true );
}

__~debug:filemanager{error_log( print_r( $_REQUEST, true ) , 3, "/tmp/mylog" );}

if ( !sizeof( $_REQUEST ) )
{
    $result[ 'error' ] = "PHP code received no \$_REQUEST?";
    echo (json_encode($result));
    exit();
}

if ( isset( $_REQUEST[ 'refresh' ] ) )
{
  $result[ "_fs_refresh" ] = "#";
  echo (json_encode($result));
  exit();
}

date_default_timezone_set("UTC");

if ( !isset( $_REQUEST[ '_logon' ] ) || !strlen( $_REQUEST[ '_logon' ] ) )
{
    $result[ 'error' ] = "PHP code received no \$_REQUEST";
    echo (json_encode($result));
    exit();
}
$logon = $_REQUEST[ '_logon' ];

function collect_download_files( $path, &$files ) {
    // A disappearing input or a symlink invalidates the entire selection.
    if ( is_link( $path ) || !is_readable( $path ) || realpath( $path ) !== getcwd() . '/' . $path ) {
        return false;
    }
    if ( is_file( $path ) ) {
        $files[$path] = true;
        return true;
    }
    $entries = is_dir( $path ) ? @scandir( $path ) : false;
    if ( $entries === false ) {
        return false;
    }
    foreach ( array_diff( $entries, ['.', '..'] ) as $name ) {
        if ( strpbrk( $name, "\r\n" ) !== false ||
             !collect_download_files( "$path/$name", $files ) ) {
            return false;
        }
    }
    return true;
}

if ( isset( $_REQUEST[ '_udphost' ] ) &&
     isset( $_REQUEST[ '_udpport' ] ) &&
     isset( $_REQUEST[ '_uuid' ] )
    ) {
    $udp_socket = socket_create(AF_INET, SOCK_DGRAM, SOL_UDP);
    $udpmsg = Array( "_uuid"    => $_REQUEST[ '_uuid' ] );
}

if ( !isset( $_REQUEST[ 'compression' ] ) )
{
    $result[ 'error' ] = "No compression method received?";
    echo (json_encode($result));
    exit();
}
        
if ( !isset( $_REQUEST[ 'selectedfiles' ] ) )
{
  $result[ 'notice' ] = "No files selected";
  echo (json_encode($result));
  exit();
}

$userdir = "results/users/$logon/";
$dir     = "__docroot:html5__/__application__/$userdir";

// change into the user directory

ob_start();
if ( !chdir( $dir ) )
{
  $cont = ob_get_contents();
  ob_end_clean();
  $result[ "error" ] = "could not change to directory " . $dir . " " . $cont;
  echo (json_encode($result));
  exit();
}
ob_end_clean();

if ( isset( $udpmsg ) ) {
    $udpmsg[ "status" ] = "<i>Collecting file information. Depending on the number of files discovered, collecting this information could take a minute or more per 100k files.</i>";
    $json_msg = json_encode( $udpmsg );
    
    socket_sendto( $udp_socket,
                   $json_msg,
                   strlen( $json_msg ),
                   0,
                   $_REQUEST[ '_udphost' ],
                   $_REQUEST[ '_udpport' ] );
}

if ( !is_array( $_REQUEST['selectedfiles'] ) ) {
    echo json_encode( ['error' => 'Invalid file selection'] );
    exit();
}
$files = [];
foreach ( $_REQUEST['selectedfiles'] as $encoded ) {
    $path = is_string( $encoded ) ? base64_decode( $encoded, true ) : false;
    if ( $path !== false && substr( $path, 0, 2 ) === './' ) {
        $path = substr( $path, 2 );
    }
    if ( $path === false || $path === '' || strpbrk( $path, "\r\n\0" ) !== false ||
         !collect_download_files( $path, $files ) ) {
        echo json_encode( ['error' => 'A selected file or directory is missing or unreadable. Refresh the listing and retry.'] );
        exit();
    }
}
$outfiles = array_keys( $files );

if ( $_REQUEST['compression'] === 'no' ) {
    $links = [];
    foreach ( $outfiles as $path ) {
        $links[] = "$userdir$path";
    }
    echo json_encode( ['status' => '', 'outfiles' => $links] );
    exit();
}

if ( !count( $outfiles ) )
{
   $result[ "status" ] = "";
   $result[ 'error' ] = 'no existing files found';
   echo json_encode( $result );
   exit();
}

$pkgname = "__application___{$logon}_" . date( "YmdHisT", time() );

// setup the command

$cmd = "";
switch( $_REQUEST[ 'compression' ] )
{
   case "tar" :
      $cmd = "tar cf ";
      $suffix = ".tar";
      $add = " -T -";
      break;
   case "gz" :
      $cmd = "tar zcf ";
      $suffix = ".tar.gz";
      $add = " -T -";
      break;
   case "bz2" :
      $cmd = "tar jcf ";
      $suffix = ".tar.bz2";
      $add = " -T -";
      break;
   case "xz" :
      $cmd = "tar Jcf ";
      $suffix = ".tar.xz";
      $add = " -T -";
      break;
   case "zip" :
      $cmd = "xargs -d '\\n' zip";
      $suffix = ".zip";
      $add = " -@";
      break;
   default :
      $result[ "error" ] = "unsupported compression method " . $_REQUEST[ 'compression' ];
      $result[ "status" ] = "";
      echo (json_encode($result));
      exit();
}

$odir = $_REQUEST[ '_base_directory' ];

$target = $odir . "/" . $pkgname . $suffix;

$filelist = $odir . "/_file_list";

ob_start();
if ( false === file_put_contents( $filelist, join( "\n", array_map( function ( $path ) { return "./$path"; }, $outfiles ) ) . "\n" ) )
{
   $cont = ob_get_contents();
   ob_end_clean();
   $result[ "status" ] = "";
   $result[ "error" ] = "could not create write filenames " . $filelist . " " . $cont;
   echo (json_encode($result));
   exit();
}
ob_end_clean();

// instead write outfiles to file in $odir and cat | xargs...

if ( isset( $udpmsg ) ) {
    $udpmsg[ "status" ] = "<i>starting " . $_REQUEST[ 'compression' ] . " compression of selected files</i>";
    $json_msg = json_encode( $udpmsg );
    
    socket_sendto( $udp_socket,
                   $json_msg,
                   strlen( $json_msg ),
                   0,
                   $_REQUEST[ '_udphost' ],
                   $_REQUEST[ '_udpport' ] );
}

$cmd .= " " . escapeshellarg( $target ) . $add . " < " . escapeshellarg( $filelist );

switch ( $pid = pcntl_fork() ) {
    case -1 : {
        $result[ "status" ] = "";
        $result[ 'error' ] = "Server error: unable to create process";
        echo json_encode( $result );
        exit();
    }

    case 0 : {
        exec( $cmd, $command_output, $exit_code );
        exit( $exit_code );
    }        

    default : {
        $count = 0;
        $sz = 0;
        foreach ( $outfiles as $v ) {
            $stat = stat( $v );
            $sz += $stat[ 'size' ];
        }
        $sx = 'b';
        if ( $sz > 1024 )
        { 
            $sz /= 1024;
            $sx = "Kb";
            if ( $sz > 1024 )
            { 
                $sz /= 1024;
                $sx = "Mb";
                if ( $sz >= 1024 )
                { 
                    $sz /= 1024;
                    $sx = "Gb";
                    if ( $sz >= 1024 )
                    { 
                        $sz /= 1024;
                        $sx = "Tb";
                        if ( $sz >= 1024 )
                        { 
                            $sz /= 1024;
                            $sx = "Pb";
                        }
                    }
                }
            }
            $sz = round( $sz, 2 );
        }
        $totsz = "$sz $sx";

        if ( !pcntl_waitpid( $pid, $status, WNOHANG ) ) {
            do {
                $res = pcntl_waitpid( $pid, $status, WNOHANG );
                if ( isset( $udpmsg ) && !$res && !( ++$count % 5 ) ) {
                    clearstatcache();
                    $sz = is_file( $target ) ? filesize( $target ) : 0;
                    $sx = 'b';
                    if ( $sz > 1024 )
                    { 
                        $sz /= 1024;
                        $sx = "Kb";
                        if ( $sz > 1024 )
                        { 
                            $sz /= 1024;
                            $sx = "Mb";
                            if ( $sz >= 1024 )
                            { 
                                $sz /= 1024;
                                $sx = "Gb";
                                if ( $sz >= 1024 )
                                { 
                                    $sz /= 1024;
                                    $sx = "Tb";
                                    if ( $sz >= 1024 )
                                    { 
                                        $sz /= 1024;
                                        $sx = "Pb";
                                    }
                                }
                            }
                        }
                        $sz = round( $sz, 2 );
                    }

                    $udpmsg[ "status" ] = "<i>" . $_REQUEST[ 'compression' ] . " compression of files totaling $totsz is currently $sz $sx</i>";
                    $json_msg = json_encode( $udpmsg );
                    
                    socket_sendto( $udp_socket,
                                   $json_msg,
                                   strlen( $json_msg ),
                                   0,
                                   $_REQUEST[ '_udphost' ],
                                   $_REQUEST[ '_udpport' ] );
                }
                if ( !$res ) {
                    sleep( 1 );
                }
            } while( !$res );
        }
        break;
    }        
}

if ( !pcntl_wifexited( $status ) || pcntl_wexitstatus( $status ) !== 0 || !is_file( $target ) ) {
    if ( is_file( $target ) ) {
        unlink( $target );
    }
    echo json_encode( ['error' => 'Could not archive the entire selection. Refresh the listing and retry.'] );
    exit();
}

clearstatcache();
$stat = stat( $target );
$sz = $stat[ 'size' ];
$sx = 'b';
if ( $sz > 1024 )
{ 
    $sz /= 1024;
    $sx = "Kb";
    if ( $sz > 1024 )
    { 
        $sz /= 1024;
        $sx = "Mb";
        if ( $sz >= 1024 )
        { 
            $sz /= 1024;
            $sx = "Gb";
            if ( $sz >= 1024 )
            { 
                $sz /= 1024;
                $sx = "Tb";
                if ( $sz >= 1024 )
                { 
                    $sz /= 1024;
                    $sx = "Pb";
                }
            }
        }
    }
    $sz = round( $sz, 2 );
}

$result[ 'status' ] = "<i>Completed: " . $_REQUEST[ 'compression' ] . " compression of files totaling $totsz resulted in a file of $sz $sx</i>";
$result[ 'outfiles' ] = array( str_replace( "__docroot:html5__/__application__/", "", $target ) );

// $result[ 'outfile_tag' ] = $result[ 'outfiles' ][ 0 ];
echo json_encode( $result );
