function verdict = run_sil_test(modelName, harnessName, vectorFile, resultDir, fixedStepStr)
%RUN_SIL_TEST 벡터 파일 1개(TC 1개)를 SIL 하네스에서 실행하고 허용오차 판정.
%   verdict = run_sil_test('ASW_LowbeamController','ASW_LowbeamController_SILHarness', ...
%                          'C:/.../TC_..._001_vectors.csv','C:/.../04_results/2026-06-12_1430','0.005')
%
%   산출물 (resultDir에 저장):
%     <TC>_verdict.json  판정 결과
%     <TC>_signals.mat   SimulationOutput 로그
%     <TC>_<신호>.png    기대 vs 실제 비교 플롯 (EXP_ 신호별)

[~, vecBase] = fileparts(vectorFile);
tcId = erase(vecBase, '_vectors');
verdict = struct('status','error','message','','tcId',tcId,'mode','SIL', ...
                 'verdict','ERROR','signals',[]);
try
    if ~isfolder(resultDir), mkdir(resultDir); end
    fixedStep = str2double(fixedStepStr);

    %% 1. 벡터 파일 파싱 (CSV/Excel 공통: readcell)
    C = readcell(vectorFile);
    header = string(C(1,:));
    % 첫 열은 메타행(문자)과 데이터행(숫자)이 섞여 있어 셀 단위로 변환
    firstCol = cellfun(@(c) string(c), C(2:end,1));
    isMeta = startsWith(firstCol, '#');
    isMeta(ismissing(firstCol)) = false;
    metaRows = C([false; isMeta], :);
    dataRows = C([false; ~isMeta], :);

    nCol = numel(header);
    types  = repmat("double", 1, nCol);
    absTol = zeros(1, nCol);
    relTol = zeros(1, nCol);
    params = struct('name',{},'value',{});
    for m = 1:size(metaRows,1)
        key = string(metaRows{m,1});
        switch upper(key)
            case "#TYPE"
                for k = 2:nCol
                    if ~ismissing_cell(metaRows{m,k}), types(k) = string(metaRows{m,k}); end
                end
            case "#ABSTOL"
                for k = 2:nCol
                    if ~ismissing_cell(metaRows{m,k}), absTol(k) = tonum(metaRows{m,k}); end
                end
            case "#RELTOL"
                for k = 2:nCol
                    if ~ismissing_cell(metaRows{m,k}), relTol(k) = tonum(metaRows{m,k}); end
                end
            case "#PARAM"
                p = struct('name', string(metaRows{m,2}), 'value', tonum(metaRows{m,3}));
                params(end+1) = p; %#ok<AGROW>
            otherwise
                error('알 수 없는 메타행: %s', key);
        end
    end

    data = cellfun(@tonum, dataRows);
    tGrid = data(:,1);

    % 시간 격자 검증: 단조 증가 + FixedStep 정수배
    if any(diff(tGrid) <= 0)
        error('time 열이 단조 증가가 아님');
    end
    ratio = tGrid / fixedStep;
    if any(abs(ratio - round(ratio)) > 1e-9)
        error('time 값이 FixedStep(%g)의 정수배가 아님', fixedStep);
    end

    inIdx  = find(~startsWith(header,'EXP_') & header ~= "time");
    expIdx = find(startsWith(header,'EXP_'));
    if isempty(expIdx)
        error('EXP_ 기대출력 열이 없음');
    end

    %% 2. 입력 Dataset 구성 (버스: dot-notation → struct-of-timeseries)
    ds = Simulink.SimulationData.Dataset;
    roots = unique(arrayfun(@(i) extractBefore_or_self(header(i),'.'), inIdx));
    for r = 1:numel(roots)
        rootName = roots(r);
        cols = inIdx(arrayfun(@(i) extractBefore_or_self(header(i),'.') == rootName, inIdx));
        if numel(cols) == 1 && ~contains(header(cols),'.')
            elem = make_ts(data(:,cols), tGrid, types(cols));
        else
            elem = struct();
            for c = cols
                leafPath = extractAfter(header(c),'.');
                elem = set_nested(elem, split(leafPath,'.'), make_ts(data(:,c), tGrid, types(c)));
            end
        end
        ds = ds.addElement(elem, char(rootName));
    end

    %% 3. SimulationInput 구성 및 SIL 실행
    load_system(modelName);
    sltest.harness.load(modelName, harnessName);

    simIn = Simulink.SimulationInput(harnessName);
    simIn = simIn.setExternalInput(ds);
    simIn = simIn.setModelParameter('LoadExternalInput','on', ...
        'StopTime', num2str(tGrid(end)), ...
        'SaveOutput','on','SaveFormat','Dataset','SignalLogging','on');
    for p = 1:numel(params)
        simIn = simIn.setVariable(char(params(p).name), params(p).value);
    end

    out = sim(simIn);
    save(fullfile(resultDir, [tcId '_signals.mat']), 'out');

    %% 4. 허용오차 비교 (compare_tolerance가 유일한 판정 권위)
    expSpec = struct('name',{},'values',{},'absTol',{},'relTol',{});
    for e = expIdx
        s = struct('name', erase(header(e),'EXP_'), ...
                   'values', data(:,e), 'absTol', absTol(e), 'relTol', relTol(e));
        expSpec(end+1) = s; %#ok<AGROW>
    end
    cmp = compare_tolerance(out.yout, tGrid, expSpec);

    %% 5. 플롯 저장
    for s = 1:numel(cmp.signals)
        sg = cmp.signals(s);
        try
            f = figure('Visible','off');
            stairs(tGrid, sg.expected, 'k--', 'LineWidth', 1.2); hold on;
            stairs(tGrid, sg.actual, 'b-');
            failMask = ~sg.sampleOk;
            if any(failMask)
                plot(tGrid(failMask), sg.actual(failMask), 'rx', 'MarkerSize', 8);
            end
            grid on; xlabel('time [s]'); ylabel(sg.name, 'Interpreter','none');
            title(sprintf('%s — %s [%s]', tcId, sg.name, sg.verdict), 'Interpreter','none');
            legend({'expected','actual','fail'},'Location','best');
            safeName = regexprep(char(sg.name), '[^\w]', '_');
            exportgraphics(f, fullfile(resultDir, [tcId '_' safeName '.png']));
            close(f);
        catch
            % 플롯 실패는 판정에 영향 없음
        end
    end

    %% 6. 판정 기록
    verdict.signals = cmp.signals;
    if all(strcmp({cmp.signals.verdict}, 'PASS'))
        verdict.verdict = 'PASS';
    else
        verdict.verdict = 'FAIL';
    end
    verdict.status = 'ok';
    verdict.message = '';
catch ME
    verdict.status = 'error';
    verdict.message = ME.message;
    % 체크섬/코드 불일치 패턴 감지 → 명시적 STOP 신호
    if contains(lower(ME.message), {'checksum','out of date','code generation'})
        verdict.message = ['[STOP: 모델↔생성코드 불일치 의심 — 재빌드 금지, 사용자 보고 필요] ' ME.message];
    end
end

txt = jsonencode(verdict, 'PrettyPrint', true);
fid = fopen(fullfile(resultDir, [tcId '_verdict.json']),'w');
if fid > 0, fwrite(fid, txt); fclose(fid); end
fprintf('===RESULT_JSON_BEGIN===\n%s\n===RESULT_JSON_END===\n', txt);
end

%% ---- 로컬 함수 ----
function ts = make_ts(vals, tGrid, typeStr)
vals = cast_type(vals, typeStr);
ts = timeseries(vals, tGrid);
ts.DataInfo.Interpolation = tsdata.interpolation('zoh');
end

function v = cast_type(v, typeStr)
t = char(typeStr);
if startsWith(t,'enum:')
    return; % 정수값 그대로 (enum 멤버명 미지원 시)
end
switch t
    case 'boolean', v = logical(v);
    case {'double','single','uint8','uint16','uint32','int8','int16','int32'}
        v = cast(v, t);
end
end

function s = set_nested(s, pathParts, val)
if numel(pathParts) == 1
    s.(char(pathParts(1))) = val;
else
    f = char(pathParts(1));
    if ~isfield(s, f), s.(f) = struct(); end
    s.(f) = set_nested(s.(f), pathParts(2:end), val);
end
end

function r = extractBefore_or_self(str, delim)
if contains(str, delim), r = extractBefore(str, delim); else, r = str; end
end

function n = tonum(c)
if isnumeric(c), n = double(c);
elseif islogical(c), n = double(c);
elseif ismissing_cell(c), n = NaN;
else, n = str2double(string(c));
end
end

function tf = ismissing_cell(c)
tf = (isnumeric(c) && isempty(c)) || (any(ismissing(string(c))) && ~isnumeric(c));
end
