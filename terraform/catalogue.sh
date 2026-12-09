#!/bin/bash
export PATH=$PATH:/usr/local/bin
APP_VERSION="$1"
echo "app version: $APP_VERSION"
yum install python3.11-devel python3.11-pip git -y
pip3.11 install ansible botocore boto3
cd /tmp
ansible-pull -U https://github.com/Naveen209/ansible-roboshop-roles-tf.git \ -e component=catalogue \ -e app_version="$APP_VERSION" \ main.yaml