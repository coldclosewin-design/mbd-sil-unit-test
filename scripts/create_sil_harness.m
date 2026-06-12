function result = create_sil_harness(modelName, harnessDir)
%CREATE_SIL_HARNESS SIL 하네스를 재사용하거나 외부 저장 방식으로 생성.
%   result = create_sil_harness('ASW_LowbeamController', 'C:/.../TestArtifacts/ASW_.../harness')
%
%   - 기존 하네스(<모델>_SILHarness)가 있으면 재사용 (result.reused = true)
%   - 없으면 sltest.harness.create(..., 'SaveExternally', true, 'VerificationMode','SIL')
%   - AUTOSAR 등으로 SIL 모드 생성 실패 시: Normal 하네스 생성 후 컴포넌트 블록에
%     SIL SimulationMode를 설정하는 폴백을 시도 (result.fallback = true)
%   - 원본 .slx는 절대 수정하지 않는다.

result = struct('status','error','message','','model',modelName, ...
                'harness','', 'reused',false, 'fallback',false);
harnessName = [modelName '_SILHarness'];
try
    load_system(modelName);

    % 1) 재사용 (harness info 구조체의 이름 필드는 버전에 따라 name/Name)
    existing = sltest.harness.find(modelName);
    for i = 1:numel(existing)
        if isfield(existing,'name'), exName = existing(i).name; else, exName = existing(i).Name; end
        if strcmp(exName, harnessName)
            result.harness = harnessName;
            result.reused = true;
            result.status = 'ok';
            result.message = '기존 하네스 재사용';
            emit(result); return;
        end
    end

    if ~isfolder(harnessDir), mkdir(harnessDir); end

    % 2) SIL 모드로 생성 시도
    try
        sltest.harness.create(modelName, ...
            'Name', harnessName, ...
            'SaveExternally', true, ...
            'HarnessPath', harnessDir, ...
            'Source', 'Signal Editor', ...
            'VerificationMode', 'SIL');
        result.harness = harnessName;
        result.status = 'ok';
        result.message = 'SIL 하네스 생성 완료';
    catch firstErr
        % 3) 폴백: Normal 하네스 + 컴포넌트 블록 SIL 모드
        sltest.harness.create(modelName, ...
            'Name', harnessName, ...
            'SaveExternally', true, ...
            'HarnessPath', harnessDir, ...
            'Source', 'Signal Editor', ...
            'VerificationMode', 'Normal');
        sltest.harness.load(modelName, harnessName);
        % 하네스 내 테스트 대상 컴포넌트(모델 블록 또는 서브시스템) 탐색
        comp = find_system(harnessName, 'SearchDepth', 1, 'BlockType', 'ModelReference');
        if isempty(comp)
            comp = find_system(harnessName, 'SearchDepth', 1, 'BlockType', 'SubSystem', ...
                               'Name', modelName);
        end
        if isempty(comp)
            error('SIL 폴백 실패: 하네스에서 테스트 대상 컴포넌트를 찾지 못함. 원 에러: %s', ...
                  firstErr.message);
        end
        set_param(comp{1}, 'SimulationMode', 'Software-in-the-loop (SIL)');
        save_system(harnessName);
        result.harness = harnessName;
        result.fallback = true;
        result.status = 'ok';
        result.message = sprintf('Normal 하네스 + 컴포넌트 SIL 모드 폴백 적용 (원 에러: %s)', ...
                                 firstErr.message);
    end

    % 상태 꼬임 방지: 닫아두고 실행 시점에 다시 load
    try, sltest.harness.close(modelName, harnessName); catch, end
catch ME
    result.status = 'error';
    result.message = ME.message;
end
emit(result);
end

function emit(s)
txt = jsonencode(s, 'PrettyPrint', true);
fprintf('===RESULT_JSON_BEGIN===\n%s\n===RESULT_JSON_END===\n', txt);
end
