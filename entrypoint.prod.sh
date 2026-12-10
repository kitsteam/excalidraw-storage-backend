#!/bin/sh

echo "Looking for the database ..."
while ! pg_isready -q -d "$STORAGE_URI"
do
  echo "Waiting for database."
  sleep 2
done
echo "Found database."
echo "Starting the application..."
# The image contains no package manager, so this line repeats the start:prod
# script of package.json.
exec node dist/main
