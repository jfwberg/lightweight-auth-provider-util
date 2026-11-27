REM Create a new Scratch Org
call sf org create scratch --definition-file ../config/project-scratch-def.json --alias "lightweightauthproviderutil" --set-default

REM Lightweight - Apex Unit Test Util v2@2.9.0-1
call sf package install -p "04tP3000002MBWjIAO" -w 30

REM Lightweight - OAuth DPoP Util@0.1.0-3
call sf package install -p "04tP3000002MBTVIA4" -w 30

REM Lightweight - REST Util@0.16.0-1
call sf package install -p "04tP3000002MEWDIA4" -w 30

REM PERMISSION SETS
call sf org assign permset --name "Lightweight_Apex_Unit_Test_Util_v2"
call sf org assign permset --name "DPoP_Utilities"
call sf org assign permset --name "Nonce_Admin"
call sf org assign permset --name "Lightweight_REST_Util"


REM OPTIONAL :: Lightweight - Auth Provider Util v2
call sf package install -p "04tP3000000MVUzIAO" -w 30
call sf org assign permset --name "Lightweight_Auth_Provider_Util"
