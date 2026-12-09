#!/bin/bash

mc=minio-client

$mc mirror --overwrite --remove \
  /var/www/apps/www.auctionline.ch/opt/ \
  s3-algo/backup-ssg/auctionline/opt/
