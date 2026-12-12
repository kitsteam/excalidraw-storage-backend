#!/bin/sh

echo "Starting the application..."
# The image contains no package manager, so this line repeats the start:prod
# script of package.json.
exec node dist/main
