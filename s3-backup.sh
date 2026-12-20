#!/usr/bin/env bash
# Tested on Synology DSM 7.1.1
# Packages installed:
# aws-cli/1.40.40 - https://github.com/aws/aws-cli/tree/1.40.40
# age v1.2.1 - https://github.com/FiloSottile/age/releases/tag/v1.2.1
set -euo pipefail

SOURCE_PATH="/volume1/Folder"
BUCKET="bucketname"
KEY="devicename-folder-$(date +"%Y-%m-%d-%H-%M-%S").tar.age"
DEST_PATH="s3://$BUCKET/$KEY"
EXPECTED_SIZE="$((1 * 1024 * 1024 * 1024 * 1024))" # 1 TB
STORAGE_CLASS="DEEP_ARCHIVE" # See https://docs.aws.amazon.com/cli/latest/reference/s3/cp.html

echo "Copying $SOURCE_PATH to $DEST_PATH"

tar --exclude "@eaDir" -cvf - -C "$SOURCE_PATH" . |
age -e -p -o - |
aws s3 cp - "$DEST_PATH" --storage-class "$STORAGE_CLASS" --expected-size "$EXPECTED_SIZE"

# S3 can finish the upload even if tar or age failed. Only tag after pipeline success.
aws s3api put-object-tagging --bucket "$BUCKET" --key "$KEY" \
    --tagging 'TagSet=[{Key=BackupStatus,Value=Complete}]'
echo "Backup marked complete: $DEST_PATH"

# Instructions to decrypt and extract the file from s3:
# aws s3 cp "s3://bucket-name/foo.tar.age - | age -d - | tar xvf -
