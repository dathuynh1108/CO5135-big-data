#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
project_dir="$(pwd -P)"
runtime="$project_dir/.runtime"
conf="$runtime/hadoop-conf"
namenode='hdfs://127.0.0.1:19000'
health='http://127.0.0.1:19870/jmx?qry=Hadoop:service=NameNode,name=NameNodeInfo'

if [[ -z "${HADOOP_HOME:-}" ]] && command -v brew >/dev/null; then
  HADOOP_HOME="$(brew --prefix hadoop)/libexec"
fi
if [[ -z "${JAVA_HOME:-}" ]] && command -v brew >/dev/null; then
  brew_java="$(brew --prefix openjdk@17)/libexec/openjdk.jdk/Contents/Home"
  if [[ -x "$brew_java/bin/java" ]]; then
    JAVA_HOME="$brew_java"
  fi
fi
: "${HADOOP_HOME:?Set HADOOP_HOME to the Hadoop 3.5.0 installation}"
: "${JAVA_HOME:?Set JAVA_HOME to a JDK 17 installation}"
export HADOOP_HOME JAVA_HOME
hdfs="$HADOOP_HOME/bin/hdfs"
[[ -x "$hdfs" && -x "$JAVA_HOME/bin/java" ]] || {
  echo 'Hadoop and Java executables are required' >&2
  exit 1
}
java_version="$("$JAVA_HOME/bin/java" -version 2>&1)"
if [[ "$java_version" != *'version "17.'* ]]; then
  echo 'Set JAVA_HOME to JDK 17 for Spark 3.5 and Hadoop 3.5.' >&2
  exit 1
fi

export HADOOP_CONF_DIR="$conf"
export HADOOP_LOG_DIR="$runtime/hadoop-logs"
export HADOOP_PID_DIR="$runtime/hadoop-pids"
mkdir -p "$conf" "$HADOOP_LOG_DIR" "$HADOOP_PID_DIR"
export HADOOP_HEAPSIZE_MAX=768
if [[ -f "$HADOOP_HOME/etc/hadoop/log4j.properties" ]]; then
  cp "$HADOOP_HOME/etc/hadoop/log4j.properties" "$conf/"
fi

case "${1:-}" in
  start)
    if [[ "$project_dir" == *'&'* || "$project_dir" == *'<'* || "$project_dir" == *'>'* ]]; then
      echo 'Choose a project path without XML metacharacters.' >&2
      exit 1
    fi
    mkdir -p "$runtime/hdfs/name" "$runtime/hdfs/data"
    cat >"$conf/core-site.xml" <<XML
<configuration>
  <property><name>fs.defaultFS</name><value>$namenode</value></property>
  <property><name>hadoop.tmp.dir</name><value>$runtime/hdfs/tmp</value></property>
</configuration>
XML
    cat >"$conf/hdfs-site.xml" <<XML
<configuration>
  <property><name>dfs.namenode.name.dir</name><value>$runtime/hdfs/name</value></property>
  <property><name>dfs.datanode.data.dir</name><value>$runtime/hdfs/data</value></property>
  <property><name>dfs.replication</name><value>1</value></property>
  <property><name>dfs.namenode.http-address</name><value>127.0.0.1:19870</value></property>
  <property><name>dfs.datanode.address</name><value>127.0.0.1:19866</value></property>
  <property><name>dfs.datanode.http.address</name><value>127.0.0.1:19864</value></property>
  <property><name>dfs.datanode.ipc.address</name><value>127.0.0.1:19867</value></property>
  <property><name>dfs.datanode.hostname</name><value>127.0.0.1</value></property>
</configuration>
XML
    if [[ ! -f "$runtime/hdfs/name/current/VERSION" ]]; then
      "$hdfs" namenode -format -nonInteractive >"$HADOOP_LOG_DIR/format.log" 2>&1 || {
        cat "$HADOOP_LOG_DIR/format.log" >&2
        exit 1
      }
    fi
    for role in namenode datanode; do
      status="$("$hdfs" --daemon status "$role" 2>&1 || true)"
      if [[ "$status" != *"is running"* ]]; then
        "$hdfs" --daemon start "$role"
      fi
    done
    for _ in {1..60}; do
      if curl -fsS --max-time 2 "$health" 2>/dev/null |
        python3 -c 'import json,sys
try:
    bean = json.load(sys.stdin)["beans"][0]
    ready = len(json.loads(bean["LiveNodes"])) == 1 and not bean["Safemode"]
except (ValueError, KeyError, IndexError):
    ready = False
sys.exit(not ready)'; then
        printf '%s\n' "$JAVA_HOME" >"$conf/java-home"
        echo "HDFS ready at $namenode (one live DataNode)"
        exit 0
      fi
      sleep 1
    done
    echo "HDFS failed to become writable. Inspect $HADOOP_LOG_DIR." >&2
    exit 1
    ;;
  stop)
    "$hdfs" --daemon stop datanode
    "$hdfs" --daemon stop namenode
    ;;
  version)
    "$hdfs" version
    ;;

  report)
    "$hdfs" dfsadmin -report
    ;;
  *)
    echo 'Usage: bash cluster.sh {start|stop|report|version}' >&2
    exit 2
    ;;
esac
