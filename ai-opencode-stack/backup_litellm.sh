#!/bin/bash

full_path=$(realpath $0)
dir_path=$(dirname $full_path)

current_date=`date +%F_%T`
litellm_backups=${dir_path}/backups/litellm/${current_date}
mkdir -p ${litellm_backups}


docker exec litellm-db-container pg_dump -U litellm litellm | gzip > ${litellm_backups}/litellm-db.sql.gz
docker exec litellm-container sh -c 'lite http request GET /router/settings -H "Authorization: Bearer ${LITELLM_MASTER_KEY}"' > ${litellm_backups}/router-settings.gz
docker exec litellm-container sh -c 'lite http request GET /model/info -H "Authorization: Bearer ${LITELLM_MASTER_KEY}"' > ${litellm_backups}/model-info.gz
docker cp litellm-container:/app/litellm/config.yaml ${litellm_backups}/config.yaml
docker exec litellm-container sh -c 'env | grep LITELLM_MASTER_KEY' > ${litellm_backups}/LITELLM_MASTER_KEY
docker exec litellm-container sh -c 'env | grep LITELLM_SALT_KEY' > ${litellm_backups}/LITELLM_SALT_KEY
docker inspect litellm-container --format '{{range .Config.Env}}{{println .}}{{end}}' > ${litellm_backups}/litellm.env.bak
