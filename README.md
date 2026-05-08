# dbt PoC (with DuckDB + uv)

## 1. dbt가 뭔가

**dbt (data build tool)** 는 데이터 웨어하우스 안에서 **"T (Transform)"** 만 담당하는 도구다.
즉 ETL의 E/L (Extract, Load) 은 안 한다. 이미 웨어하우스에 적재된 raw 데이터를
**SQL `SELECT` 문으로 모델링** 해서 분석용 테이블/뷰로 변환하는 일만 한다.

핵심 아이디어는 단 하나다:

> **"분석가가 SELECT 문만 쓰면, dbt가 알아서 CREATE TABLE / VIEW / 의존성 / 테스트 / 문서화를 해준다."**

전통적 SQL 워크플로 vs dbt:

| 항목 | 전통 SQL | dbt |
|---|---|---|
| 테이블 생성 | `CREATE TABLE ... AS SELECT ...` 직접 작성 | `SELECT` 만 쓰면 dbt가 DDL 생성 |
| 의존성 관리 | 사람이 실행 순서 외움 | `ref()` 매크로로 DAG 자동 구성 |
| 테스트 | 수동 쿼리로 검증 | `not_null`, `unique`, `relationships` 등을 YAML 선언 |
| 문서화 | Confluence/Wiki 별도 작성 | 코드에서 자동 생성 (`dbt docs`) |
| 환경 분리 (dev/prod) | 수동 스키마 변경 | `target` 프로파일로 분리 |
| 버전관리 | SQL 파일이 여기저기 흩어짐 | Git 친화적 프로젝트 구조 |

## 2. 왜 쓰는가 (필요성)

1. **재현성**: `dbt run` 한 방으로 같은 결과가 나온다. 사람이 쿼리 순서대로 실행하다 한 단계 빼먹는 사고가 사라진다.
2. **의존성 그래프**: `ref('stg_orders')` 처럼 모델끼리 참조하면 dbt가 DAG를 만들어 위상정렬로 실행한다.
3. **테스트 내장**: 컬럼 단위(unique, not_null, accepted_values)와 모델 단위(custom SQL test) 검증을 코드로 관리.
4. **환경 분리**: 같은 코드로 dev 스키마 / prod 스키마에 배포 — 휴먼 에러 차단.
5. **문서/계보(lineage)**: 모델 간 의존 그래프를 자동 시각화해서 임팩트 분석이 쉽다.
6. **모듈화/재사용**: Jinja 매크로로 SQL 보일러플레이트 제거. 패키지(dbt hub)로 외부 매크로 재사용 가능.

## 3. 핵심 개념 7가지

- **Model**: `models/*.sql` 안의 `SELECT` 문 하나 = 하나의 테이블 또는 뷰.
- **Source**: 외부에서 들어온 raw 테이블 선언. `source('raw', 'orders')` 로 참조.
- **Seed**: `seeds/*.csv` 정적 데이터를 테이블로 적재 (`dbt seed`).
- **ref()**: 모델 간 참조 매크로. dbt가 실제 스키마/DB 이름을 환경에 맞게 치환.
- **Materialization**: 모델을 어떻게 물리적으로 만들 것인지 — `view`, `table`, `incremental`, `ephemeral`.
- **Test**: `schema.yml`에 선언하는 데이터 품질 검증.
- **Profile**: `~/.dbt/profiles.yml` 에 정의한 DB 접속 정보. 프로젝트는 코드, 접속은 환경별 분리.

## 4. 이 PoC 구성

- **언어 런타임**: Python 3.12 + [uv](https://docs.astral.sh/uv/)
- **dbt 어댑터**: `dbt-duckdb` (DuckDB 임베디드. 별도 DB 서버 불필요 — 파일 1개)
- **시나리오**: 가상의 커머스 raw 데이터(`raw_customers`, `raw_orders`) → staging 정제 → marts 집계
- **검증**: dbt 내장 테스트 (`not_null`, `unique`, `relationships`, `accepted_values`)

## 5. 빠른 실행 (재현 절차)

```bash
# 0) 의존성 설치 (한 번만)
cd /home/ubuntu/private/vibe/dbt-poc
uv sync

# 1) seed 데이터 적재 (CSV → DuckDB 테이블)
uv run dbt seed --profiles-dir .

# 2) 모델 빌드
uv run dbt run --profiles-dir .

# 3) 데이터 품질 테스트
uv run dbt test --profiles-dir .

# 4) 결과 조회
uv run python -c "import duckdb; con=duckdb.connect('dev.duckdb'); print(con.sql('SELECT * FROM main_marts.customer_orders LIMIT 10'))"
```

## 6. 디렉토리 구조

```
dbt-poc/
├── pyproject.toml             # uv 프로젝트 정의 (dbt-duckdb 의존성)
├── dbt_project.yml            # dbt 프로젝트 설정
├── profiles.yml               # DB 접속 (PoC라 프로젝트에 같이 둠)
├── seeds/
│   ├── raw_customers.csv
│   └── raw_orders.csv
├── models/
│   ├── staging/
│   │   ├── _sources.yml       # source 선언
│   │   ├── _schema.yml        # staging 모델 테스트
│   │   ├── stg_customers.sql
│   │   └── stg_orders.sql
│   └── marts/
│       ├── _schema.yml        # marts 모델 테스트
│       └── customer_orders.sql
└── dev.duckdb                 # (실행 후 생성) DuckDB 데이터 파일
```

## 7. 자주 만나는 모드

- 개발 중 빠른 반복: `dbt run --select stg_customers+` (해당 모델과 그 후손만)
- 변경된 것만: `dbt run --select state:modified+ --state ./target-prev`
- 전체 빌드+테스트 한방: `dbt build`
