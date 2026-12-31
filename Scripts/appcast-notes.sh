#!/bin/sh
# Older copies also read these notes directly from the feed.
set -eu
version=$1
changelog=${2:-CHANGELOG.md}
awk -v v="## [$version]" '
    index($0, v) == 1 {
        found=1
        print "      <description sparkle:format=\"markdown\"><![CDATA["
    }
    /^\[[^]]+\]:/ {next}
    found {gsub(/]]>/, "]]]]><![CDATA[>"); print}
    END {
        if (!found) exit 1
        print "]]></description>"
    }
' "$changelog"
