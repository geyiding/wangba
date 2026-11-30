#!/usr/bin/env bash
# 把 wangba-demo.html（Artifact 片段格式）包成可直接用浏览器打开的完整页面 index.html
set -e
cd "$(dirname "$0")"
{
  echo '<!doctype html>'
  echo '<html lang="zh-CN"><head><meta charset="utf-8">'
  echo '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">'
  echo '</head><body>'
  cat wangba-demo.html
  echo '</body></html>'
} > index.html
echo "built index.html"
