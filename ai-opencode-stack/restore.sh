#!/bin/bash

full_path=$(realpath $0)
dir_path=$(dirname $full_path)

LITELLM_BACKUP_PATH=$1

if [ ! -d ${LITELLM_BACKUP_PATH} ] ;
then
    echo "./restore.sh <LITELLM_BACKUP_PATH>"
    exit -1
fi

if [ ! -f ${LITELLM_BACKUP_PATH}/litellm-db.sql.gz ] ;
then
    echo "There is no backup file to restore by path '${LITELLM_BACKUP_PATH}/litellm-db.sql.gz'"
    exit -2
fi

# Stop the services
docker compose -f docker-compose.yml down litellm db

# Drop and recreate the database for a clean restore
docker exec -i litellm-db-container psql -U litellm -d postgres -c "DROP DATABASE IF EXISTS litellm;"
docker exec -i litellm-db-container psql -U litellm -d postgres -c "CREATE DATABASE litellm;"

# Restore from gzipped SQL dump
gunzip -c ${LITELLM_BACKUP_PATH}/litellm-db.sql.gz | docker exec -i litellm-db-container psql -U litellm -d litellm

# Restore main config
cp ${litellm_backups}/config.yaml ${dir_path}/litellm.ai/config.yaml

# Restart the services
docker compose -f docker-compose.yml up litellm db
