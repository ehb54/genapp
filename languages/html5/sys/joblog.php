<?php

require_once "__docroot:html5__/__application__/ajax/ga_db_lib.php";

function logjobstart( $error_json_exit = false, $cache = "" )
{
   global $ga_db_errors;

   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
       return false;
   }

   $now = ga_db_output( ga_db_date() );

   $insert[ '_id'          ] = $_REQUEST[ '_uuid'    ];
   $insert[ 'menu'         ] = $GLOBALS[ 'menu'      ];
   $insert[ 'module'       ] = $GLOBALS[ 'module'    ];
   $insert[ 'project'      ] = $GLOBALS[ 'project'   ];
   $insert[ 'user'         ] = $GLOBALS[ 'logon'     ];
   $insert[ 'directory'    ] = $GLOBALS[ 'dir'       ];
   $insert[ 'directorylog' ] = $GLOBALS[ 'logdir'    ];
   $insert[ 'command'      ] = $GLOBALS[ 'command'   ];
   $insert[ 'resource'     ] = $GLOBALS[ 'resource'  ];
   $insert[ 'jobweight'    ] = $GLOBALS[ 'jobweight' ];
   if ( isset( $GLOBALS[ 'details' ] ) ) {
       $insert[ 'details'    ] = $GLOBALS[ 'details' ];
   }
   if ( isset( $GLOBALS[ "nojobcontrol" ] ) ) {
       $insert[ 'nojobcontrol'    ] = $GLOBALS[ 'nojobcontrol' ];
   }
   if ( isset( $GLOBALS[ "numproc" ] ) ) {
       $insert[ 'numprocs'    ] = $GLOBALS[ 'numproc' ];
   }
   if ( isset( $GLOBALS[ "xsedeproject" ] ) ) {
       $insert[ 'xsedeproject'  ] = $GLOBALS[ 'xsedeproject' ];
   }
   if ( isset( $GLOBALS[ 'next_job_environment' ] ) ) {
       $insert[ 'next_job_environment' ] = $GLOBALS[ 'next_job_environment' ];
   }
   $insert[ 'when'         ] = Array( $now );
   $insert[ 'start'        ] = $now;
   $insert[ 'status'       ] = Array( "started" );
   $insert[ 'remoteip'     ] = $GLOBALS[ 'REMOTE_ADDR' ];
   if ( !empty( $cache ) ) {
      $insert[ 'cache'     ] = $cache;
   }
   if ( isset( $GLOBALS[ 'modal' ] ) && $GLOBALS[ 'modal' ] ) {
       $insert[ 'modal' ] = true;
   }
   if ( isset( $GLOBALS[ 'notify' ] ) && $GLOBALS[ 'notify' ] ) {
       $insert[ 'notify' ] = $GLOBALS[ 'notify' ];
   }
   
   if ( !ga_db_status(
             ga_db_insert(
                 'jobs', 
                 '', 
                 $insert, 
                 [], 
                 $error_json_exit ) 
        )
       ) {
      if ( $error_json_exit )
      {
         $results[ 'error' ] = $ga_db_errors;
         $results[ '_status' ] = 'complete';
         echo (json_encode($results));
         exit();
      }
      return false;
   }
   return true;
}   

function logjobupdate( $status, $log_end = false, $error_json_exit = false, $uuid = false )
{
   global $ga_db_errors;

   $GLOBALS['wascancelled'] = false;

   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
       return false;
   }

   $now = ga_db_output( ga_db_date() );
   $uuid = $uuid ? $uuid : $_REQUEST[ '_uuid' ];
   __~debug:cancel{error_log( "joblogupdate( $status,.. ) uuid: $uuid\n", 3, "/tmp/mylog" );}

   $update[ '$push' ][ 'when'    ] = $now;
   $update[ '$push' ][ 'status'  ] = $status;
   if ( $log_end )
   {
       $update[ '$set' ][ 'end' ] = $now;
       if ( $doc = ga_db_output(
                ga_db_findOne( 
                    'jobs',
                    '',
                    [ '_id' => $uuid ],
                    [], 
                    [], 
                    $error_json_exit 
                ) 
            ) 
           ) {
           if ( in_array( "cancelled", (array) $doc[ 'status' ], true ) ) {
               __~debug:cancel{error_log( "joblogupdate( $status,.. ) skipping end since cancelled uuid: $uuid\n", 3, "/tmp/mylog" );}
               $GLOBALS['wascancelled'] = true;
               return true;
           }
           $update[ '$set' ][ 'duration' ] = ga_db_date_secs_diff( $now, $doc[ 'start' ] );
       }
   }
   __~debug:cancel{error_log( "joblogupdate( $status,.. ) uuid: $uuid\n", 3, "/tmp/mylog" );}

   if ( !ga_db_status( 
             ga_db_update(
                 'jobs', 
                 '', 
                 [ '_id' => $uuid ], 
                 $update, 
                 [], 
                 $error_json_exit
             ) 
        ) 
       ) {
      if ( $error_json_exit )
      {
         $results[ 'error' ] = $ga_db_errors;
         $results[ '_status' ] = 'complete';
         echo (json_encode($results));
         exit();
      }
      return false;
   }
   return true;
}

function logcache( $uuid, $error_json_exit = false ) {
    __~debug:cache{error_log( "joblog logcache " . $GLOBALS[ 'cache' ] . " module is " . $GLOBALS[ 'module' ] . " job id is " . $uuid .  "\n", 3, "/tmp/php_errors" );}
    global $ga_db_errors;

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        return false;
    }      

    $now = ga_db_output( ga_db_date() );
    
    $key = $GLOBALS[ 'module' ] . "/" . $GLOBALS[ "getmenumoduleproject" ] . "/" . ( $GLOBALS[ 'cache' ] == "public" ? "_public" : $GLOBALS[ 'logon' ] );

    $update[ '_id'          ] = $key;
    $update[ 'jobid'        ] = $uuid;
    $update[ 'module'       ] = $GLOBALS[ 'module' ];
    $update[ 'menu'         ] = $GLOBALS[ 'menu' ];
    $update[ 'project'      ] = $GLOBALS[ "getmenumoduleproject" ];

    if ( !ga_db_status( 
              ga_db_update( 
                  'cache',
                  '',
                  [ '_id' => $key ],
                  $update,
                  [ "upsert" => true ],
                  $error_json_exit 
              ) 
         ) 
        ) {
      if ( $error_json_exit )
      {
         $results[ 'error' ] = $ga_db_errors;
         $results[ '_status' ] = 'complete';
         echo (json_encode($results));
         exit();
      }
      return false;
   }
   return true;
}

function cache_check( $key, $error_json_exit = false ) {
    __~debug:cache{error_log( "joblog cache_check key $key\n", 3, "/tmp/php_errors" );}

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        return false;
    }      

    if ( $doc = 
         ga_db_output( 
             ga_db_findOne(
                 'cache',
                 '',
                 [ '_id' => "$key/_public" ],
                 [],
                 [], 
                 $error_json_exit
             ) 
         )
        ) {
        __~debug:cache{error_log( "joblog cache_check found uuid " . $doc[ 'jobid' ] . "\n", 3, "/tmp/php_errors" );}
        $GLOBALS[ "cached_uuid" ] = $doc[ "jobid" ];
        return true;
    } 
    if ( $doc = 
         ga_db_output(
             ga_db_findOne(
                 'cache',
                 '',
                 [ "_id" => "$key/" . $GLOBALS[ 'logon' ] ],
                 [],
                 [], 
                 $error_json_exit
             )
         )
        ) {
        __~debug:cache{error_log( "joblog cache_check found uuid " . $doc[ 'jobid' ] . "\n", 3, "/tmp/php_errors" );}
        $GLOBALS[ "cached_uuid" ] = $doc[ "jobid" ];
        return true;
    } 
    return false;
}

function jqgrid_jobs( $error_json_exit = false, $user = NULL )
{
   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
       return false;
   }      

   if ( $GLOBALS[ 'jqgrid_jobs' ] = 
        ga_db_output( 
            ga_db_find( 
                'jobs',
                '',
                [ "user" => is_null( $user ) ? $GLOBALS[ 'logon' ] : $user, "deleted" => [ '$exists' => false ] ],
                [],
                $error_json_exit
            ) 
        ) 
       ) {
       return true;
   }
   return false;
}

function isprojectlocked( $checkproject,  $error_json_exit = false )
{
   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
       return false;
   }      

   if ( $doc = ga_db_output(
            ga_db_findOne(
                'joblock',
                '',
                [ 'name' => $checkproject ],
                [],
                [], 
                $error_json_exit
            ) 
        )
       ) {
       return true;
   }
   return false;
}

function getprojectdir( $jobid,  $error_json_exit = false )
{
   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
       return false;
   }      

   if ( $doc = ga_db_output( 
            ga_db_findOne(
                'jobs',
                '',
                [ "_id" => $jobid, "user" => $GLOBALS[ 'logon' ] ],
                [],
                [], 
                $error_json_exit 
            ) 
        ) 
       ) {
      if ( isset( $doc[ 'directory' ] ) )
      {
         $GLOBALS[ "getprojectdir" ] = $doc[ 'directory' ];
         $GLOBALS[ "getprojectlogdir" ] = isset( $doc[ 'directorylog' ] ) ? $doc[ 'directorylog' ] : $doc[ 'directory' ];
         return true;
      }
      return false;
   }
   return false;
}

function job_detail_directory( $directory, $details )
{
   // Module details normally record the relative directory containing a run's
   // durable outputs (for example, "run_name/module/").  Older applications
   // may use details as display text instead, so only accept an unambiguous
   // relative directory and never use it to construct an arbitrary path.
   if ( !is_string( $directory ) || !is_string( $details ) ||
        !preg_match( '/^[A-Za-z0-9_-]+(?:\/[A-Za-z0-9_-]+)*\/?$/', $details ) ) {
      return '';
   }
   return rtrim( $directory, '/' ) . '/' . trim( $details, '/' );
}

function job_saved_path_is_removed( $user, $paths, $token, $error_json_exit = false )
{
   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
      return false;
   }
   $affected = array();
   $cursor = ga_db_output( ga_db_find( 'jobs', '', [ 'user' => $user ], [], [], $error_json_exit ) );
   foreach ( $cursor as $record ) {
      $job = (array) $record;
      $project = isset( $job[ 'project' ] ) ? $job[ 'project' ] : '';
      $details = isset( $job[ 'details' ] ) ? $job[ 'details' ] : '';
      if ( !preg_match( '/^[A-Za-z0-9_]+$/', $project ) ||
           !preg_match( '/^[A-Za-z0-9_-]+(?:\/[A-Za-z0-9_-]+)*\/?$/', $details ) ) {
         continue;
      }
      $job_path = $project . '/' . trim( $details, '/' );
      $matches = false;
      foreach ( $paths as $path ) {
         if ( $path == $project || $path == $job_path ||
              strpos( $job_path, $path . '/' ) === 0 ||
              strpos( $path, $job_path . '/' ) === 0 ) {
            $matches = true;
            break;
         }
      }
      if ( !$matches || !isset( $job[ '_id' ] ) ) {
         continue;
      }
      if ( !ga_db_status( ga_db_update(
               'jobs', '', [ '_id' => $job[ '_id' ] ],
               [ '$set' => [ 'saved_files_removed' => [ 'token' => $token, 'paths' => $paths ] ] ],
               [], $error_json_exit ) ) ) {
         return false;
      }
      $affected[] = $job[ '_id' ];
   }
   return $affected;
}

function restore_job_saved_paths( $jobids, $token, $error_json_exit = false )
{
   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
      return false;
   }
   foreach ( $jobids as $jobid ) {
      if ( !ga_db_status( ga_db_update(
               'jobs', '', [ '_id' => $jobid, 'saved_files_removed.token' => $token ],
               [ '$unset' => [ 'saved_files_removed' => 1 ] ], [], $error_json_exit ) ) ) {
         return false;
      }
   }
   return true;
}

function getmenumodule( $jobid,  $error_json_exit = false )
{
   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
       return false;
   }      

   ## reset user to check if cached module & has permissions ?

   ## if ( $doc = ga_db_output( ga_db_findOne( 'jobs', '', [ "_id" => $jobid, "user" => $GLOBALS[ 'logon' ] ], [], $error_json_exit ) ) ) {
   if ( $doc = ga_db_output(
            ga_db_findOne(
                'jobs',
                '',
                [ "_id" => $jobid ],
                [],
                [], 
                $error_json_exit
            )
        )
       ) {
      if ( isset( $doc[ 'menu' ] ) && isset( $doc[ 'module' ] ) )
      {
         if ( isset( $doc[ 'status'] ) ) {
            $doc['status'] = (array) $doc['status'];
         }
         $GLOBALS[ "getmenumodule"        ] = $doc[ 'menu' ] . "/" . $doc[ 'module' ];
         $GLOBALS[ "getmenumoduleproject" ] = ( isset( $doc[ 'project'      ] ) && strlen( $doc[ 'project'       ] ) ) ? $doc[ 'project' ] : 'no_project_specified';
         $GLOBALS[ "getmenumoduledir"     ] = ( isset( $doc[ 'directory'    ] ) && strlen( $doc[ 'directory'     ] ) ) ? $doc[ 'directory' ] : '_no_project_dir_';
         $GLOBALS[ "getmenumodulelogdir"  ] = ( isset( $doc[ 'directorylog' ] ) && strlen( $doc[ 'directorylog'  ] ) ) ? $doc[ 'directorylog' ] : $GLOBALS[ "getmenumoduledir" ];
         $GLOBALS[ "getmenumoduledetaildir" ] = isset( $doc[ 'details' ] )
             ? job_detail_directory( $GLOBALS[ "getmenumoduledir" ], $doc[ 'details' ] )
             : '';
         $GLOBALS[ "getmenumodulesavedfilesremoved" ] = isset( $doc[ 'saved_files_removed' ] ) && $doc[ 'saved_files_removed' ];
         $GLOBALS[ "getmenumodulestatus"  ] = ( isset( $doc[ 'status'       ] ) && count ( $doc[ 'status'        ] ) ) ? end($doc[ 'status' ] ) : '';
         $GLOBALS[ "wascancelled"         ] = $GLOBALS[ "getmenumodulestatus"  ] == "cancelled";
         $GLOBALS[ "cache"                ] =  isset( $doc[ 'cache' ] ) ? $doc[ 'cache' ] : "";
         $GLOBALS[ "module"               ] = $doc[ 'module' ];
         $GLOBALS[ "menu"                 ] = $doc[ 'menu' ];
         $GLOBALS[ "jobweight"            ] = isset( $doc[ 'jobweight' ] ) ? $doc[ 'jobweight' ] : 0;
         $GLOBALS[ "jobstart"             ] = $doc[ 'start' ];
         if ( isset( $doc[ 'notify' ] ) ) {
             $GLOBALS[ "notify"    ] = $doc[ 'notify' ];
         }
         if ( ( isset( $doc[ 'user' ] ) && $doc[ 'user' ] == $GLOBALS[ 'logon' ] ) ||
              $GLOBALS[ "cache" ] == "public"  ) {
             return true;
         } else {
             $appjson = json_decode( file_get_contents( "__appconfig__" ) );
             if ( !isset( $appjson->restricted ) ||
                  !isset( $appjson->restricted->admin ) ||
                  !in_array( $GLOBALS[ 'logon' ], $appjson->restricted->admin ) ) {
                 return false;
             }    
             return true;
         }
      }
      return false;
   }
   return false;
}

function clearprojectlock( $projectdir,  $error_json_exit = false )
{
   global $ga_db_errors;

   $GLOBALS[ 'lasterror' ] = "";
   $GLOBALS[ 'lastnotice' ] = "";

   $parts = explode( "/", $projectdir );
   $dk = end( $parts );
   if ( !isprojectlocked( $projectdir, $error_json_exit ) )
   {
      $GLOBALS[ 'lastnotice' ] = "Project '$dk' is not locked. ";
      return false;
   }

   if ( !ga_db_status(
             ga_db_remove(
                 'joblock',
                 '',
                 [ "name" => $projectdir ],
                 [ 'justOne' => true ],
                 $error_json_exit
             ) 
        )
       ) {
       if ( isprojectlocked( $projectdir, $error_json_exit ) )
       {
           $GLOBALS[ 'lasterror' ] = "Could not remove lock on project '$dk'. " . $ga_db_errors;
       } else {
           $GLOBALS[ 'lastnotice' ] = "Project '$dk' is no longer locked. " . $ga_db_errors;
           return true;
       }
   }
   return true;
}

function removejob( $jobid, $error_json_exit = false )
{
    global $ga_db_errors;

    $GLOBALS[ 'lasterror' ] = "";

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        $GLOBALS[ 'lasterror' ] = $ga_db_errors;
        return false;
    }

    $now = ga_db_output( ga_db_date() );

    $update[ '$set' ][ 'deleted'    ] = true;
    if ( !ga_db_status(
              ga_db_update(
                  'jobs',
                  '',
                  [ '_id' => $jobid ],
                  $update,
                  [],
                  $error_json_exit
              )
         )
        ) {
        if ( $error_json_exit )
        {
            $results[ 'error' ] = $ga_db_errors;
            $results[ '_status' ] = 'complete';
            echo (json_encode($results));
            exit();
        }
        return false;
    }

    if ( null !== 
         ga_db_output(
             ga_db_findOne(
                 'cache',
                 '',
                 [ 'jobid' => $jobid ],
                 [],
                 [], 
                 $error_json_exit
             )
         )
        ) {
        if ( !ga_db_status(
                  ga_db_remove(
                      'cache',
                      '',
                      [ "jobid" => $jobid ],
                      [],
                      $error_json_exit
                  )
             )
            ) {
            if ( $error_json_exit )
            {
                $results[ 'error' ] = $ga_db_errors;
                $results[ '_status' ] = 'complete';
                echo (json_encode($results));
                exit();
            }
            return false;
        }
    }
    return true;
}

function cached_msg( $jobid,  $error_json_exit = false )
{
   global $ga_db_errors;

   $GLOBALS[ 'lasterror' ] = "";
   $GLOBALS[ 'cached_msg' ] = "";

   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
      $GLOBALS[ 'lasterror' ] = $ga_db_errors;
      return false;
   }

   if ( $doc = 
        ga_db_output(
            ga_db_findOne(
                'cache',
                'msgs',
                [ '_id' => $jobid ],
                [],
                [], 
                $error_json_exit
            )
        )
       ) {
       $GLOBALS[ 'cached_msg' ] = $doc[ 'data' ];
       return true;
   } else {
       return false;
   }
}   

function cached_progress( $jobid,  $error_json_exit = false )
{
   global $ga_db_errors;

   $GLOBALS[ 'lasterror' ] = "";
   $GLOBALS[ 'cached_progress' ] = "";

   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
      $GLOBALS[ 'lasterror' ] = $ga_db_errors;
      return false;
   }

   if ( $doc =
        ga_db_output(
            ga_db_findOne(
                'cache',
                'msgs',
                [ '_id' => $jobid ],
                [],
                [], 
                $error_json_exit
            )
        )
       ) {
      $json = json_decode( $doc[ 'data' ], true );
      if ( isset( $json[ '_progress' ] ) )
      {
         $GLOBALS[ 'cached_progress' ] = $json[ '_progress' ];
         return true;
      }
   }
   return false;
}

## take an array of files and extract the project directories
function get_projects( $files, $error_json_exit = false )
{
    $uniq = array_flip( preg_replace( '/\/.*/', '', $files ) );
    $base = $GLOBALS[ 'dir' ] . $GLOBALS[ 'logon' ] . "/";
    $result = array();
    foreach ( $uniq as $k => $v )
    {
        $result[] = $base . $k;
    }
    return $result;   
}

function get_projects_locked( $files, $error_json_exit = false )
{
    $uniq = array_flip( preg_replace( '/\/.*/', '', $files ) );
    $base = $GLOBALS[ 'dir' ] . $GLOBALS[ 'logon' ] . "/";
    $result = array();
    foreach ( $uniq as $k => $v )
    {
        $projdir = $base . $k;
        if ( isprojectlocked( $projdir, $error_json_exit ) )
        {
            $result[] = $k;
        }
    }
    return $result;
}

## Return the active project names recorded for one user.  Project roots are
## user-owned lifecycle records; they are deliberately distinct from arbitrary
## directories under results/users/<user>/.
function active_project_names( $user, $error_json_exit = false )
{
    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        return false;
    }

    $names = array();
    if ( $doc = ga_db_output(
             ga_db_findOne( 'users', '', [ 'name' => $user ], [], [], $error_json_exit )
         ) ) {
        if ( isset( $doc[ 'project' ] ) &&
             ( is_array( $doc[ 'project' ] ) || is_object( $doc[ 'project' ] ) ) ) {
            foreach ( $doc[ 'project' ] as $entry ) {
                foreach ( (array) $entry as $name => $metadata ) {
                    if ( preg_match( '/^[a-zA-Z0-9_]+$/', $name ) ) {
                        $names[] = (string) $name;
                    }
                }
            }
        }
    }
    return array_values( array_unique( $names ) );
}

## Remove active project identities after their exact registered root
## directories have been removed.  Historical job records retain their project
## labels and directories for audit/reporting purposes.
function remove_active_projects( $user, $projects, $error_json_exit = false )
{
    $projects = array_values( array_unique( array_filter( $projects, function( $name ) {
        return is_string( $name ) && preg_match( '/^[a-zA-Z0-9_]+$/', $name ) && $name != 'no_project_specified';
    } ) ) );
    if ( !count( $projects ) ) {
        return true;
    }
    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        return false;
    }
    if ( !( $doc = ga_db_output(
              ga_db_findOne( 'users', '', [ 'name' => $user ], [], [], $error_json_exit )
          ) ) ) {
        return false;
    }

    $remaining = array();
    $existing_projects = isset( $doc[ 'project' ] ) &&
        ( is_array( $doc[ 'project' ] ) || is_object( $doc[ 'project' ] ) )
        ? $doc[ 'project' ] : array();
    foreach ( $existing_projects as $entry ) {
        $kept = array();
        foreach ( (array) $entry as $name => $metadata ) {
            if ( !in_array( (string) $name, $projects, true ) ) {
                $kept[ $name ] = $metadata;
            }
        }
        if ( count( $kept ) ) {
            $remaining[] = $kept;
        }
    }

    return ga_db_status(
        ga_db_update(
            'users', '', [ 'name' => $user ], [ '$set' => [ 'project' => $remaining ] ], [], $error_json_exit
        )
    );
}

function totalweight( $error_json_exit = false ) {
    global $ga_db_errors;
    __~debug:jobweight{error_log( "totalweight() called:\n", 3, "/tmp/mylog" );}

    if ( !isset( $GLOBALS[ 'logon' ] ) ) {
        return 0;
    }

    $GLOBALS[ 'lasterror' ] = "";

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        $GLOBALS[ 'lasterror' ] = $ga_db_errors;
        return false;
    }

    if ( $doc =
         ga_db_output(
             ga_db_command(
                 '',
                 [
                  'aggregate' => 'joblock',
                  'pipeline' =>
                  [ [ '$match' =>  [ 'user' => $GLOBALS[ 'logon' ] ] ], [ '$group' => [ '_id' =>  '', 'totalweight' => [ '$sum' => '$jobweight' ] ] ], [ '$project' => [ '_id' => 0, 'totalweight' => '$totalweight' ] ] ]
                 ],
                 [], 
                 $error_json_exit
             )
         )
        ) {
        __~debug:jobweight{error_log( "totalweight() returns:\n" . json_encode( $doc, JSON_PRETTY_PRINT ), 3, "/tmp/mylog" );}
        if ( isset( $doc[ 'result' ] ) &&
             isset( $doc[ 'result' ][ 0 ] ) &&
             isset( $doc[ 'result' ][ 0 ][ 'totalweight' ] ) ) {
            return $doc[ 'result' ][ 0 ][ 'totalweight' ];
        }
    }

    return 0;
}

function logrunning( $error_json_exit = false ) {
    global $ga_db_errors;

    $GLOBALS[ 'lasterror' ] = "";

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        $GLOBALS[ 'lasterror' ] = $ga_db_errors;
        return false;
    }

    if ( !( $doc = 
            ga_db_output(
                ga_db_findOne(
                    'apps',
                    'global',
                    [ '_id' => "__application__" ],
                    [],
                    [], 
                    $error_json_exit 
                ) 
            )
         )
        ) {
        if ( !ga_db_status(
                  ga_db_insert(
                      'apps',
                      'global',
                      [ '_id' => "__application__" ],
                      [],
                      $error_json_exit
                  )
             )
            ) {
            if ( $error_json_exit )
            {
                $results[ 'error' ] .= $ga_db_errors;
                $results[ '_status' ] = 'complete';
                echo (json_encode($results));
                exit();
            }
            return false;
        }
    }

    $set_array = [ '$push' => [ "pid" => [ "where" => "local", "pid" => getmypid(), "what" => "parent" ] ] ];

    if ( __~xsedeproject{1}0 && 
         $doc = ga_db_output(
             ga_db_findOne(
                 'jobs',
                 '',
                 [ "_id" => $_REQUEST[ '_uuid' ], "user" => $GLOBALS[ 'logon' ] ],
                 [ 'xsedeproject' => 1 ],
                 [], 
                 $error_json_exit
             )
         )
        ) {
        $set_array[ '$set' ] = array( "xsedeproject" =>  $doc[ 'xsedeproject' ] );
    }

    if ( !ga_db_status(
              ga_db_update(
                  'running',
                  '', 
                  [ '_id' => $_REQUEST[ '_uuid' ], "user" => $GLOBALS[ 'logon' ] ],
                  $set_array,
                  [ "upsert" => true ],
                  $error_json_exit
              )
         )
        ) {
        $GLOBALS[ 'lasterror' ]  = "Error updating. " . $ga_db_errors;
        return false;
    }

    return true;
}

function logrunningresource( $uuid, $resource, $nodes, $nodesppn, $error_json_exit = false ) {
    global $ga_db_errors;

    $GLOBALS[ 'lasterror' ] = "";

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        $GLOBALS[ 'lasterror' ] = $ga_db_errors;
        return false;
    }

    if ( __~xsedeproject{1}0 && 
         $doc = ga_db_output(
             ga_db_findOne(
                 'jobs',
                 '',
                 [ "_id" => $uuid ],
                 [ 'xsedeproject' => 1 ],
                 [], 
                 $error_json_exit
             )
         )
        ) {

         $update = [];
         $update[ "_id" ] = "__application__:$resource:" . $doc[ 'xsedeproject' ];

         if ( !ga_db_status( 
                   ga_db_update(
                       'appresourceproject', 
                       'global', 
                       $update, 
                       $update, 
                       [ "upsert" => true ], 
                       $error_json_exit
                   ) 
              )
             ) {
             $GLOBALS[ 'lasterror' ]  = "Error updating. " . $ga_db_errors;
             return false;
         }
    }

    if ( !ga_db_status( 
              ga_db_update(
                  'running', 
                  '', 
                  [ "_id" => $uuid ],
                  [ '$set' => [ "resource" => $resource
                                ,"nodes"   => intval( $nodes )
                                ,"nodeppn" => intval( $nodesppn ) ] ],
                  [ "upsert" => true ], 
                  $error_json_exit
                  
              )
         )
        ) {
        $GLOBALS[ 'lasterror' ]  = "Error updating. " . $ga_db_errors;
        return false;
    }

    if ( !ga_db_status( 
              ga_db_update(
                  'jobs', 
                  '',
                  [ "_id" => $uuid ],
                  [ '$set' => [ "numprocs" => intval( $nodes * $nodesppn )
                                ,"nodes"   => intval( $nodes )
                                ,"nodeppn" => intval( $nodesppn ) ] ],
                  [ "upsert" => true ], 
                  $error_json_exit
              )
         )
        ) {
        $GLOBALS[ 'lasterror' ]  = "Error updating. " . $ga_db_errors;
        return false;
    }

    return true;
}

function logstoprunning( $error_json_exit = false, $uuid = false ) {
    global $ga_db_errors;

    $GLOBALS[ 'lasterror' ] = "";

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        $GLOBALS[ 'lasterror' ] = $ga_db_errors;
        return false;
    }

   if ( !ga_db_status(
             ga_db_remove(
                 'running',
                 '',
                 [ "_id" => $uuid ? $uuid : $_REQUEST[ '_uuid' ] ],
                 [ "justOne" => true  ],
                 $error_json_exit 
             )
        )
       ) {
        $GLOBALS[ 'lasterror' ]  = "Error updating. " . $ga_db_errors;
        return false;
    }

    return true;
}

function jobcancel( $jobs, $error_json_exit = false, $is_admin = false, $no_cancel_notice_msg = false, $owner = null ) {
    __~debug:cancel{error_log( "jobcancel() called with jobs of " . print_r( $jobs, true ), 3, "/tmp/mylog" );}

    $GLOBALS[ 'lasterror' ] = "";
    $GLOBALS[ 'lastnotice' ] = "";

    global $ga_db_errors;

    $appconfig = "__appconfig__";
    $appjsona = json_decode( file_get_contents( $appconfig ), true );
    if ( !isset( $appjsona[ 'resources' ] ) ) {
        $GLOBALS[ 'lasterror' ] = "Internal error: could not find resource configuration information in appconfig.json";
        require_once "__docroot:html5__/__application__/ajax/mail.php";
        error_mail( "[joblog.php jobcancel()] " . $GLOBALS[ 'lasterror' ] );
        return false;
    }
        
    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        $GLOBALS[ 'lasterror' ] = $ga_db_errors;
        return false;
    }

    // Legacy managers set logon to the session user or the verified admin's selected user.
    $owner = $owner ?? ( $GLOBALS[ 'logon' ] ?? null );
    if ( !is_string( $owner ) || $owner === '' || !is_array( $jobs ) ||
         !$jobs || count( array_filter( $jobs, 'is_string' ) ) !== count( $jobs ) ) {
        $GLOBALS[ 'lasterror' ] = "No valid owner or job selection for cancellation.";
        return false;
    }

    // Validate the entire selection before any updates, including the non-running fallback.
    $selection = [ '_id' => [ '$in' => array_values( $jobs ) ] ];
    $result = ga_db_find( 'jobs', '', $selection + [ 'user' => $owner ], [ 'directory' => 1 ], [], $error_json_exit );
    if ( !ga_db_status( $result ) ) {
        $GLOBALS[ 'lasterror' ] = "Could not read the selected jobs.";
        return false;
    }
    $directories = [];
    foreach ( ga_db_output( $result ) as $job ) {
        $directories[ $job['_id'] ] = $job['directory'] ?? null;
    }
    if ( array_diff( $jobs, array_keys( $directories ) ) ) {
        $GLOBALS[ 'lasterror' ] = "Job selection unavailable for this user.";
        return false;
    }

    $result = ga_db_find( 'running', '', $selection, [], [], $error_json_exit );
    if ( !ga_db_status( $result ) ) {
        $GLOBALS[ 'lasterror' ] = "Could not read the running jobs.";
        return false;
    }
    $runs = ga_db_output( $result );

    $context = new ZMQContext();
    $zmq_socket = $context->getSocket(ZMQ::SOCKET_PUSH, '__application__ udp pusher');
    $zmq_socket->connect("tcp://" . $appjsona['messaging']['zmqhostip'] . ":" . $appjsona['messaging']['zmqport'] );

    $fjobs = array_flip( $jobs );
    $projectlocks = array();
    $tokillparent = array();
    $tokill       = array();
    $kjobs        = array();

    foreach ( $runs as $v ) {
       $uuid = $v['_id'];
       $directory = $directories[ $uuid ];
       if ( is_string( $directory ) && $directory !== '' ) {
           // A worker can release its lock and another job can acquire the same directory.
           $result = ga_db_findOne( 'joblock', '', [ 'name' => $directory ], [ 'user' => 1 ], [], $error_json_exit );
           if ( !ga_db_status( $result ) ) {
               $GLOBALS[ 'lasterror' ] = "Could not read the project lock for cancellation.";
               return false;
           }
           $lock = ga_db_output( $result );
           if ( isset( $lock['_id'] ) && ( !isset( $lock['user'] ) || $lock['user'] === $owner ) ) {
               $projectlocks[ $directory ] = $lock['_id'];
           }
       }
       $pids = $v['pid'];
       if ( isset( $v['xsedeproject'] ) ) {
           $xsedeproject = $v['xsedeproject'];
       } else {
           unset( $xsedeproject );
       }

       foreach ( $pids as $k2 => $v2 ) {
           if ( $v2['pid'] < 2 ) {
               require_once "__docroot:html5__/__application__/ajax/mail.php";
               error_mail( "[joblog.php jobcancel()] invalid pid for kill! " . $v2[ 'pid' ] );
           } else {
               $where = $v2['where'];
               if ( $v2['what'] == "parent" ) {
                   if ( !isset( $tokillparent[ $where ] ) ) {
                       $tokillparent[ $where ] = array( $v2[ 'pid' ] );
                   } else {
                       $tokillparent[ $where ][] = $v2[ 'pid' ];
                   }
               } else {
                   if ( !isset( $tokill[ $where ] ) ) {
                       $tokill[ $where ] = array( $v2[ 'pid' ] );
                   } else {
                       $tokill[ $where ][] = $v2[ 'pid' ];
                   }
               }
           }
       }
       unset( $fjobs[ $uuid ] );
       $kjobs[ $uuid ] = true;
       ## send messages also if running about "cancelled"
       ## also manually clear job locks and push update to jobs as in jobrun.php

       if ( !logjobupdate( "cancelled", true, $error_json_exit, $uuid ) ) {
           __~debug:cancel{error_log( "jobcancel() $uuid logjobupdate error $ga_db_errors\n", 3, "/tmp/mylog" );}
       }
       logstoprunning( false, $uuid );

       $specmsg = false;

       $cancel_notice = "This job has been canceled by " . ( $is_admin ? "administrator" : "user" ) . " request";

       if ( isset( $v[ 'resource' ] ) ) {
           if ( $v[ 'resource' ] == "oscluster" &&
                isset( $v[ 'nodes' ] ) ) {
               require_once "__docroot:html5__/__application__/openstack/os_delete.php";
               os_delete( $v[ 'nodes' ], $uuid, isset( $xsedeproject ) ? $xsedeproject : $project, true );
               $specmsg = true;

               $msgobj = (object) [
                   "_uuid" => $uuid,
                   "_cancel" => "true",
                   "_status" => "cancelled",
                   "_airavata" => ""
                   ];
               
               if ( !$no_cancel_notice_msg ) {
                   $msgobj->Notice = $cancel_notice;
               }
               
               $zmq_socket->send( json_encode( $msgobj ) );

           }
       }

       if ( !$specmsg ) {
           $msgobj = (object) [
               "_uuid" => $uuid,
               "_cancel" => "true",
               "_status" => "cancelled"
               ];
               
           if ( !$no_cancel_notice_msg ) {
               $msgobj->Notice = $cancel_notice;
           }

           $zmq_socket->send( json_encode( $msgobj ) );
       }

       ## $jsonmsg = json_encode( array( "_uuid" => $uuid,
       ##                               "Notice" => $cancel_notice,
       ##                               "_status" => "cancelled" ) );
       
       ## socket_sendto( $udp_socket, $jsonmsg, strlen( $jsonmsg ), 0, $appjsona['messaging'][ 'udphostip' ], $appjsona['messaging']['udpport'] );

    }

    foreach ( $tokill as $k => $v ) {
        if ( !isset( $appjsona[ 'resources' ][ $k ] ) ) {
            $GLOBALS[ 'lasterror' ] .= "Resource $k missing from resource configuration information in appconfig.json";
            require_once "__docroot:html5__/__application__/ajax/mail.php";
            error_mail( "[joblog.php jobcancel()] " . $GLOBALS[ 'lasterror' ] );
        } else {
            $kill = $appjsona[ 'resources' ][ $k ] . " __docroot:html5__/__application__/util/ga_killprocs.pl __docroot:html5__/__application__/log $k all " . implode( ' ', $v );
            __~debug:cancel{error_log( "jobcancel() $ " . $kill . " 2>&1\n", 3, "/tmp/mylog" );}
            ob_start();
            exec( $kill, $execout );
            __~debug:cancel{error_log( "jobcancel() kill output: " . implode( "\n", $execout ) . "\n", 3, "/tmp/mylog" );}
            ob_end_clean();
        }
    }   

    foreach ( $tokillparent as $k => $v ) {
        if ( !isset( $appjsona[ 'resources' ][ $k ] ) ) {
            $GLOBALS[ 'lasterror' ] .= "Resource $k missing from resource configuration information in appconfig.json";
            require_once "__docroot:html5__/__application__/ajax/mail.php";
            error_mail( "[joblog.php jobcancel()] " . $GLOBALS[ 'lasterror' ] );
        } else {
            $kill = $appjsona[ 'resources' ][ $k ] . " __docroot:html5__/__application__/util/ga_killprocs.pl __docroot:html5__/__application__/log $k child " . implode( ' ', $v );
            __~debug:cancel{error_log( "jobcancel() $ " . $kill . " 2>&1\n", 3, "/tmp/mylog" );}
            ob_start();
            exec( $kill, $execout );
            __~debug:cancel{error_log( "jobcancel() kill children output: " . implode( "\n", $execout ) . "\n", 3, "/tmp/mylog" );}
            ob_end_clean();
        }
    }   

    ## cancel anyway
    foreach ( $fjobs as $k => $v ) {
        $uuid = $k;
        __~debug:cancel{error_log( "jobcancel() try for $uuid\n", 3, "/tmp/mylog" );}
        if ( !logjobupdate( "cancelled", true, $error_json_exit, $uuid ) ) {
            __~debug:cancel{error_log( "jobcancel() $uuid logjobupdate error $ga_db_errors\n", 3, "/tmp/mylog" );}
        }
    }

    foreach ( $projectlocks as $directory => $lockid ) {
        $result = ga_db_remove( 'joblock', '', [ '_id' => $lockid, 'name' => $directory ], [ 'justOne' => true ], $error_json_exit );
        if ( !ga_db_status( $result ) ) {
            $GLOBALS[ 'lasterror' ] = "Cancellation requested, but project lock cleanup failed.";
            return false;
        }
    }

    $msgs = count( $kjobs ) ? ( "Job id" . ( count( $kjobs ) > 1 ? "s " : " " ) . implode( ",", array_keys( $kjobs ) ) . " cancelled." ) : "";
    $msgs .= count( $fjobs ) ? ( "\nNotice; Job id" . ( count( $fjobs ) > 1 ? "s " : " " ) . implode( ",", array_keys( $fjobs ) ) . " not identified as running, but cancelled anyway." ) : "";

    $GLOBALS[ 'lastnotice' ] = $msgs;
    return true;
}

## add a project if it doesn't exist
## returns true of project exists or is added, false on add error

function addproject( $project, $desc = "system generated", $error_json_exit = false ) {
    
    global $ga_db_errors;

    if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
        return false;
    }      

    if ( $doc =
         ga_db_output(
             ga_db_findOne( 
                 'users',
                 '',
                 [ "name" => $GLOBALS[ 'logon' ] ],
                 [],
                 [], 
                 $error_json_exit
             )
         )
        ) {
        if ( !preg_match( '/^[a-zA-Z0-9_]+$/', $project ) ) {
            if ( $error_json_exit ) {
                $results[ 'error' ]   = "Invalid new project name.  It must contain only letters, numbers and underscores";
                $results[ '_status' ] = 'complete';
                echo (json_encode($results));
                exit();
            }
            return false;
        } else {
            # check for duplicate
            $addok = 1;
            if ( isset( $doc[ 'project' ] ) ) {
                foreach ( $doc[ 'project' ] as $v ) {
                    foreach ( $v as $k2 => $v2 ) {
                        if ( $k2 == $project ) {
                            $addok = 0;
                            break;
                        }
                    }
                    if ( !$addok ) {
                        break;
                    }
                }
            }

            ## do we need to set the session project?, e.g.:
            ## $_SESSION[ $window ][ 'project' ] = $project,
            ## --> done in base.php if this returns true

            if ( !$addok ) {
                return true; ## already exists
            } else {
                if ( !ga_db_status( 
                          ga_db_update(
                              'users',
                              '',
                              [ "name" => $GLOBALS['logon'] ],
                              [ '$push' =>
                                [ 'project' =>
                                  [ $project => 
                                    [
                                     'desc'    => $desc,
                                     'created' => ga_db_output( ga_db_date() )
                                    ]
                                  ]
                                ]
                              ]
                          )
                     )
                    ) {
                    if ( $error_json_exit ) {
                        $results[ 'error' ]   = $ga_db_errors;
                        $results[ '_status' ] = 'complete';
                        echo (json_encode($results));
                        exit();
                    }
                }
                return true;
            }
        }
    }
    return false;
}
    
function hasjobcontrol( $uuid, $error_json_exit = false ) {
   global $ga_db_errors;
   if ( !ga_db_status( ga_db_open( $error_json_exit ) ) ) {
       return false;
   }

   if ( $doc = ga_db_output(
            ga_db_findOne( 
                'jobs',
                '',
                [ '_id' => $uuid ],
                [ 'nojobcontrol' => 1 ], 
                [], 
                $error_json_exit 
            ) 
        ) 
       ) {
       return !( isset( $doc['nojobcontrol'] ) && $doc['nojobcontrol'] == 1 );
   }
   return true;
}
   
