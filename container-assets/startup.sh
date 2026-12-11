#!/usr/bin/env bash
# Copyright 2021 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -e

DRUSH='php -d memory_limit=-1 /usr/bin/drush'

FILE="/app/code/web/sites/default/private/salt.txt"

if [ ! -f "$FILE" ]; then
  if [ "$AUTO_INSTALL_PORTAL" == "true" ]; then
    echo "Installing drupal/restui via Composer..."
    composer require drupal/restui -o --working-dir=/app/code --no-interaction
    echo "Installing Apigee Developer Portal Kickstart site..."
    $DRUSH si apigee_devportal_kickstart --site-name="Apigee Developer Portal" \
      --account-name="$ADMIN_USER" --account-mail="$ADMIN_EMAIL" \
      --account-pass="$ADMIN_PASS" --site-mail="noreply@apigee.com" \
      --no-interaction
    echo "Enabling REST and authentication modules..."
    $DRUSH en rest restui basic_auth
    echo "Configuring Apigee Edge key provider..."
    $DRUSH config:set key.key.apigee_edge_connection_default key_provider apigee_edge_environment_variables --no-interaction
    echo "Importing default configuration..."
    $DRUSH cim --partial --source=/app/default-config
    echo "Syncing Apigee Edge entities..."
    $DRUSH apigee-edge:sync --no-interaction
    echo "Setting Drupal file permissions..."
    /set-permissions.sh --drupal_path=/app/code/web --drupal_user=www-data --httpd_group=www-data
  else
    echo "Skipping automatic portal installation (AUTO_INSTALL_PORTAL is not true)."
  fi
else
  echo "Existing installation detected; running database updates..."
  $DRUSH updb -y || true
fi

echo "Rebuilding Drupal cache..."
$DRUSH cr || true

echo "Starting supervisord..."
supervisord --nodaemon -c /etc/supervisor/conf.d/drupal-supervisor.conf
