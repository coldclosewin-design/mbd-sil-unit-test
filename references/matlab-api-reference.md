# MATLAB / Simulink Test API 레퍼런스 (R2023a+ 기준)

이 문서는 `scripts/*.m`이 사용하는 API의 배경 지식, 함정(pitfall), 트러블슈팅을 담는다.
스크립트가 처리하지 못하는 상황을 진단할 때 참조한다.

## 0. MATLAB MCP 호출 규약

- 모든 스크립트는 **문자열 인자만** 받는다 (경로, 모델명, 파일명). MCP 호출 간
  워크스페이스 상태에 의존하지 않는다.
- 모든 스크립트는 결과를 단일 JSON으로 출력한다:
  ```
  ===RESULT_JSON_BEGIN===
  { ... }
  ===RESULT_JSON_END===
  ```
  MATLAB 콘솔의 경고/로그와 무관하게 센티넬 사이만 파싱하면 된다.
  JSON에는 항상 `"status": "ok" | "error"`와 에러 시 `"message"`가 포함된다.
- 최초 실행 전에 스킬의 `scripts/`를 `TestArtifacts/_scripts/`로 복사하고:
  ```matlab
  addpath('<artifactsRoot>/TestArtifacts/_scripts');
  addpath('<프로젝트>_MBD 경로');   % 모델도 경로에 있어야 함
  ```
- 작업 디렉터리는 `<프로젝트>_MBD/` **밖**으로 (예: `TestArtifacts/<모델>/` 아래) —
  SIL 빌드 캐시·임시 파일이 모델 폴더를 오염시키지 않도록.

## 1. 모델 인트로스펙션 (`introspect_model.m`)

- `load_system(modelName)` 사용 (`open_system` 금지 — 헤드리스 안전).
  모델은 **이름으로** 로드한다. 전체 경로가 아닌 이름으로 동작하려면 모델 폴더가
  MATLAB 경로에 있어야 한다.
- 포트 열거:
  ```matlab
  inports  = find_system(model,'SearchDepth',1,'BlockType','Inport');
  outports = find_system(model,'SearchDepth',1,'BlockType','Outport');
  ```
- 컴파일 정보(타입/차원/샘플타임)는 **컴파일 모드**에서만 읽을 수 있다:
  ```matlab
  feval(model,[],[],[],'compile');
  % CompiledPortDataTypes, CompiledPortDimensions, CompiledPortComplexSignals,
  % CompiledSampleTime 을 각 포트 블록에서 get_param
  feval(model,[],[],[],'term');   % 반드시 try/cleanup으로 보장
  ```
  **함정**: `'term'`이 호출되지 않으면 모델이 컴파일 상태에 갇혀 이후 모든 호출이
  실패한다. 스크립트는 `onCleanup`으로 보장하지만, 수동 실험 후 이상하면
  `feval(model,[],[],[],'term')`을 직접 호출해 볼 것.
- 버스 타입 해석: `get_param(inport,'OutDataTypeStr')`이 `Bus: <이름>`이면
  `Simulink.Bus` 객체를 base workspace 또는 데이터 딕셔너리에서 찾는다:
  ```matlab
  dd = get_param(model,'DataDictionary');
  if ~isempty(dd)
      d = Simulink.data.dictionary.open(dd);
      sec = getSection(d,'Design Data');
      busObj = getValue(getEntry(sec, busName));
  end
  ```
  중첩 버스는 재귀적으로 leaf까지 풀어 dot-notation 이름(`In_Bus.Leaf`)으로 기록한다.
- 샘플 타임: `get_param(model,'FixedStep')`, `get_param(model,'SolverType')`.
  **`SolverType`은 `Fixed-step`이어야 한다** (SIL 결정성). 포트별 `CompiledSampleTime`과
  교차 확인하고, 5ms/10ms 혼재(멀티레이트) 모델이면 JSON에 `multirate: true`로 표시 —
  벡터는 **기본 레이트(fundamental rate, 가장 빠른 주기)** 격자로 작성한다.
- 스타일 판별: `get_param(model,'SystemTargetFile')` → `autosar.tlc`(AUTOSAR) vs
  `ert.tlc`(일반). AUTOSAR면 하네스 생성 시 폴백 경로(§3)를 염두에 둔다.

## 2. SIL 전제조건 검사 (`verify_sil_prereqs.m`)

검사 항목:

1. 라이선스: `license('test','SIMULINK_TEST')`, `license('test','RTW_Embedded_Coder')`.
2. C 컴파일러: `mex.getCompilerConfigurations('C','Selected')`가 비어 있지 않을 것.
   비어 있으면 사용자에게 `mex -setup C` 안내 후 중단.
3. 생성 코드 존재: `<프로젝트>/` 아래에서 `<모델명>_ert_rtw/` 또는
   `<모델명>_autosar_rtw/` 등 RTW 폴더와 `buildInfo.mat` (또는 소스 .c/.h) 확인.
   폴더 명명이 프로젝트마다 다를 수 있으므로 못 찾으면 사용자에게 경로를 질문.
4. 기존 코드 연결 설정:
   ```matlab
   Simulink.fileGenControl('set', ...
       'CodeGenFolder', '<프로젝트 생성코드 루트>', ...
       'CacheFolder',   '<TestArtifacts/<모델>/.cache>', ...
       'createDir', true);
   ```
   이렇게 해야 SIL이 기존 생성 코드를 찾는다.

### 체크섬 불일치 — STOP 조건

SIL 시뮬레이션은 모델 체크섬과 생성 코드의 체크섬 일치를 검증한다.
불일치(코드가 예전 모델로 생성됨, 다른 MATLAB 버전/설정으로 생성됨 등)가 감지되면
Simulink는 재빌드를 시도하려 한다.

**이 스킬의 정책: 어떤 경우에도 재빌드하지 않는다.**
- 불일치를 감지하면(§5 트러블슈팅의 에러 패턴 참조) 즉시 중단.
- 사용자에게 보고: 어떤 모델/코드가 불일치하는지, 가능한 원인(모델이 코드 생성 이후
  수정됨 / MATLAB 버전 차이 / 컨피그 차이), 그리고 해결은 사용자 측(공식 빌드 체인으로
  코드 재생성)에서 해야 함을 명시.

## 3. SIL 하네스 생성/재사용 (`create_sil_harness.m`)

- 재사용 우선:
  ```matlab
  hList = sltest.harness.find(model);
  % 이름이 '<모델명>_SILHarness'인 항목이 있으면 sltest.harness.load(model, name)
  ```
- 신규 생성:
  ```matlab
  sltest.harness.create(model, ...
      'Name', [model '_SILHarness'], ...
      'SaveExternally', true, ...
      'HarnessPath', '<TestArtifacts/<모델>/harness>', ...
      'Source', 'Signal Editor', ...
      'VerificationMode', 'SIL');
  ```
  - `'SaveExternally', true`는 **필수** — 내부 저장 하네스는 원본 .slx를 더럽힌다(수정 금지 규칙 위반).
  - `'VerificationMode','SIL'`이면 테스트 대상 컴포넌트가 생성 코드로 실행된다.
- **AUTOSAR 폴백**: `autosar.tlc` 타겟 모델에서 `VerificationMode='SIL'` 생성이
  실패하는 경우가 있다 (SWC 인터페이스/runnable 구조에 따라). 폴백 절차:
  1. `'VerificationMode','Normal'`로 하네스 생성.
  2. 하네스 안의 컴포넌트(모델 참조 블록 또는 변환 서브시스템)에 SIL 모드 설정:
     ```matlab
     set_param([harnessName '/' componentBlockName], ...
               'SimulationMode','Software-in-the-loop (SIL)');
     ```
  3. 그래도 실패하면: 해당 모델은 AUTOSAR SWC 레벨 SIL 제약이 있는 것 —
     사용자에게 보고하고 모델별 우회책을 함께 검토한다. 확인된 우회책은
     이 문서의 AUTOSAR 절에 보강할 것.
- **함정**: 하네스 작업 전 모델이 경로에 있고 이름으로 로드된 상태여야 한다.
- **함정**: 하네스 생성 직후 `sltest.harness.close(model, harnessName)` 후
  필요 시점에 다시 load하는 편이 상태 꼬임이 적다.

## 4. 벡터 로드 → SIL 실행 → 비교 (`run_sil_test.m`, `compare_tolerance.m`)

### 벡터 로드
- `detectImportOptions` + `readtable`로 CSV/Excel 모두 처리. 메타행(`#TYPE`, `#ABSTOL`,
  `#RELTOL`, `#PARAM`)은 첫 열 값의 `#` 접두사로 식별하여 데이터와 분리한다
  (스키마 상세: [vector_schema.md](vector_schema.md)).
- 시간 격자 검증: `time` 열이 단조 증가 + 모든 값이 `FixedStep`의 정수배인지 확인.
  아니면 실행 전에 에러로 중단 (Gate A 재검증에서도 동일 검사).

### 입력 Dataset 구성
- 입력 열마다:
  ```matlab
  ts = timeseries(values, timeVec);
  ts.DataInfo.Interpolation = tsdata.interpolation('zoh');  % 보간 금지(스텝 의미)
  ```
  `#TYPE` 메타행의 타입으로 캐스팅 (`boolean` → `logical`, `uint8` 등).
- 버스 입력: dot-notation 열(`In_Bus.Leaf`)을 접두사로 그룹핑하여
  struct-of-timeseries로 재조립 (Simulink는 루트 버스 Inport에 구조체-of-timeseries를 허용).
  버스 leaf 이름/순서는 `model_interface.json`과 대조 검증.
- `Simulink.SimulationData.Dataset`에 Inport 블록 이름으로 요소 추가.

### SimulationInput 구성 및 실행
```matlab
simIn = Simulink.SimulationInput(harnessName);
simIn = simIn.setExternalInput(ds);
simIn = simIn.setModelParameter('LoadExternalInput','on', ...
                                'StopTime', num2str(tEnd), ...
                                'SaveOutput','on','SaveFormat','Dataset', ...
                                'SignalLogging','on');
% #PARAM 오버라이드:
simIn = simIn.setVariable(paramName, paramValue);   % workspace/딕셔너리 변수
out = sim(simIn);
```
- **함정**: 첫 SIL 실행은 SIL 래퍼(S-function) 컴파일로 수 분 걸릴 수 있다.
- **함정**: `#PARAM` 변수가 데이터 딕셔너리에 있으면 `setVariable`의
  `'Workspace'` 옵션으로 모델 워크스페이스/글로벌을 지정해야 할 수 있다.
  실패 시 변수가 어디 정의되어 있는지(`Simulink.findVars`) 확인.

### 출력 추출 및 허용오차 비교
- `out.yout` (Dataset)에서 Outport 이름으로 요소를 찾는다.
- 실제 출력을 벡터 시간 격자에 zoh로 리샘플:
  ```matlab
  tsAct = resample(tsAct, tGrid, 'zoh');
  ```
- 판정 (신호별, 샘플별):
  ```
  pass  ⇔  모든 샘플에서  |act - exp| <= absTol + relTol * |exp|
  ```
- boolean/enum 신호는 absTol=0, relTol=0 (정확 일치)이 기본.
- 기록: 신호별 verdict, maxError, 최초 실패 시각, 실패 샘플 수.
- `compare_tolerance.m`이 **유일한 판정 권위**다 — 추후 MIL/B2B 스킬도 이 함수를 재사용한다.

## 5. 트러블슈팅

| 증상 (에러 메시지 패턴) | 원인 | 조치 |
|---|---|---|
| "checksum", "out of date", "Code generation is required", 재빌드 시도 징후 | 모델↔생성코드 불일치 | **STOP.** 재빌드 금지. 사용자에게 보고 (§2) |
| "No supported compiler" / mex 관련 | C 컴파일러 미설정 | 사용자에게 `mex -setup C` 안내 |
| 하네스 생성 시 AUTOSAR 관련 에러 | autosar.tlc 타겟 제약 | §3 AUTOSAR 폴백 |
| "model is in compiled state" 류 | 이전 introspect의 term 누락 | `feval(model,[],[],[],'term')` 후 재시도 |
| 외부 입력 매핑 에러 (포트 수/타입 불일치) | 벡터 열 ↔ Inport 불일치 | `model_interface.json`과 벡터 헤더 대조, 버스 leaf 누락 확인 |
| 버스 입력 거부 | struct-of-timeseries 필드명 ≠ Bus 요소명 | 대소문자 포함 정확히 일치시킬 것 |
| 출력에서 신호를 못 찾음 | 로깅 미설정 / Outport 이름 불일치 | `SaveFormat='Dataset'` 확인, `out.yout{i}.Name` 열거하여 실제 이름 확인 |
| `setVariable` 효과 없음 | 파라미터가 딕셔너리/모델 워크스페이스 소속 | `Simulink.findVars`로 위치 확인 후 Workspace 옵션 지정 |
| Excel 읽기에서 메타행 깨짐 | 헤더 자동 감지 오작동 | `detectImportOptions` 후 `VariableNamesRow=1`, `DataRange` 명시 |
| 멀티레이트 모델 출력 시간격자 불일치 | 5ms/10ms 혼재 | 기본 레이트 격자로 리샘플(zoh) 후 비교 — 의도된 동작 |
| 첫 실행이 매우 느림 | SIL 래퍼 컴파일 | 정상. 사용자에게 사전 고지 |
| 플롯 저장 실패 (headless) | figure 표시 불가 환경 | `figure('Visible','off')` + `exportgraphics` 사용 (스크립트 기본값) |

## 6. (참고) Simulink Test Manager 경로 — 추후 MIL/B2B 확장용

현재 스킬의 기본 실행 경로는 스크립트 `sim()`이지만, 추후 MIL↔SIL Back-to-Back
등가성 테스트는 Test Manager API가 자연스럽다:

```matlab
tf = sltest.testmanager.createTestFile('<모델>_B2B.mldatx');
ts = getTestSuites(tf); tc = createTestCase(ts,'equivalence','MILvsSIL');
% Simulation 1: Normal 모드, Simulation 2: SIL 모드 — 동일 입력
% 결과: sltest.testmanager.run, sltest.testmanager.report(rs,'report.pdf', ...)
```

- Excel 기반 입력/기대값(`tc.addInput(xlsx)`)도 지원된다.
- 단, 판정 의미가 갈리지 않도록 B2B에서도 최종 판정은 `compare_tolerance.m` 기준을
  유지한다 (Test Manager 리포트는 보조 산출물).
