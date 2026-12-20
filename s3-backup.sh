#!/usr/bin/env bash
# Tested on Synology DSM 7.1.1
# Packages installed:
# aws-cli/1.40.40 - https://github.com/aws/aws-cli/tree/1.40.40
# age v1.2.1 - https://github.com/FiloSottile/age/releases/tag/v1.2.1
set -euo pipefail

SOURCE_PATH="/volume1/Folder"
BUCKET="bucketname"
KEY="devicename-folder-$(date -u +%Y-%m-%dT%H-%M-%SZ).tar.age"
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

# Restore manually in Bash, one step at a time:
# 1. Set the bucket and exact key of a backup tagged BackupStatus=Complete.
# BUCKET="bucketname"
# KEY="devicename-folder-2026-01-01T00-00-00Z.tar.age"
#
# 2. Request a temporary copy from Deep Archive (retrieval charges apply).
# aws s3api restore-object --bucket "$BUCKET" --key "$KEY" \
#     --restore-request '{"Days":7,"GlacierJobParameters":{"Tier":"Standard"}}'
#
# 3. Repeat this check until it shows ongoing-request="false".
# aws s3api head-object --bucket "$BUCKET" --key "$KEY" --query Restore --output text
#
# 4. Before the copy expires, extract into a new directory. Enter the age passphrase when prompted.
# set -o pipefail
# RESTORE_DIR="/volume1/restore"
# mkdir "$RESTORE_DIR" && aws s3 cp "s3://$BUCKET/$KEY" - | age -d | tar -xf - -C "$RESTORE_DIR"
