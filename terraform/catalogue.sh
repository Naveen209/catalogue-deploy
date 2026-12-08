#!/bin/bash
yum install python3.11-devel python3.11-pip git -y
pip3.11 install ansible botocore boto3
cd /tmp
ansible-pull -U https://github.com/Naveen209/ansible-roboshop-roles-tf.git -e component=catalogue main.yaml