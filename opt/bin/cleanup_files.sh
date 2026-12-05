#!/bin/bash

cleanx=/usr/local/bin/cleanup.pl

cd /opt/backup/db/db_shop/

$cleanx 2 zz_delta_20


/opt/bin/inlinerotate.sh /tmp/run_pg_jobs.log 200000
