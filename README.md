# NYC Taxi Trip Analytics with Apache Spark

Big Data course project by Lương Minh Duy (2570083), Huỳnh Thành Đạt (2570161), and Đặng Nguyễn Tấn Tài (2570357).

The project processes all twelve monthly 2024 [NYC TLC Yellow Taxi releases](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page). Spark reads and writes HDFS, audits the records, builds a pickup cube, and benchmarks equivalent Parquet layouts. The analysis extends the proposal with zone-profile clustering, LSH retrieval, weighted PageRank, and a chronological destination-ranking experiment.

## Project files

- [Executed notebook](nyc-taxi-spark.ipynb)
- [English report PDF](report/report.pdf) and [LaTeX source](report/report.tex)
- [English presentation PDF](slides/slides.pdf) and [LaTeX Beamer source](slides/slides.tex)
- [Measured run](results/20261130-012655-d4889c/) with figures, CSV exports, trial-level evidence, and SQL query plans

In the report, Chapter 3 answers the data quality and pickup-pattern questions. Chapter 4 evaluates the techniques added to the analysis. Chapter 5 answers the fixed-resource scaling question.

## Reproduce the full notebook

Use macOS or Linux with Python 3.12, JDK 17, Apache Hadoop 3.5.0, Bash, and curl. The measured run used a 16 GiB Apple M1 Pro. Allow at least 5 GiB of free disk for dependencies, cached sources, HDFS copies, and Spark scratch space. The HDFS configuration uses loopback RPC and data ports and starts without SSH.

On macOS with Homebrew, the script finds Hadoop and JDK 17 if their environment variables are unset.

```bash
brew install hadoop openjdk@17
```

With a manually installed Hadoop distribution, set these paths before starting the notebook.

```bash
export JAVA_HOME=/path/to/jdk-17
export HADOOP_HOME=/path/to/hadoop-3.5.0
```

From this project directory, create the environment and execute the notebook to a new file.

```bash
uv venv --python 3.12
uv pip install -r requirements.txt
MPLBACKEND=Agg .venv/bin/jupyter nbconvert --to notebook --execute \
  --output nyc-taxi-rerun --ExecutePreprocessor.timeout=1800 \
  --ExecutePreprocessor.kernel_name=python3 nyc-taxi-spark.ipynb
```

The same environment can be used as a Jupyter kernel for **Run All**. The first cell starts one NameNode and one DataNode. Spark starts two executors with two cores and 2 GiB of heap each. A rerun writes to a new HDFS prefix and a matching directory under `results/`, including the local compressed Spark event log. Source downloads may be reused. Stop the project HDFS processes after inspection with `bash cluster.sh stop`.

## Build the report and slides

```bash
(cd report && tectonic report.tex)
(cd slides && tectonic slides.tex)
```

The report follows the shared [CO5085](https://github.com/dathuynh1108/CO5085-deep-learning/blob/main/reports/course-report.tex) and [CO5177](https://github.com/dathuynh1108/CO5177-PFDAV/blob/main/reports/course-report.tex) coursework layout. The presentation follows the proposal's Beamer style. Compiled figures and LaTeX tables preserve the measured run.

## Evidence and evaluation

| Question | Evidence from the run |
|---|---|
| Pickup patterns | Monthly, zone, weekday-hour and joint zone-weekday-hour counts. The zone totals and hourly counts reconcile to the same ledger. |
| Cleaning | Exclusive rejection counts by month, separate special-zone counts and synthetic tests of all cleaning outcomes. |
| Scaling | Byte-matched HDFS layouts, four measured repetitions per layout and input window, result digests, and Spark task metrics. |
| Clustering | January–June selection across five values of k and three seeds, fixed-centroid test on July–December, plus centroids and a zone map. |
| LSH | Recovery of exact top-five neighbors across six configurations and the resulting fractions of candidate pairs. |
| PageRank | Weighted origin–destination edges, convergence checks, inbound-volume comparison and damping-factor sensitivity. |
| Destination ranking | January–September training counts and October–December Hit@5, Macro Hit@5, and MRR@5 for all three rankings. |
