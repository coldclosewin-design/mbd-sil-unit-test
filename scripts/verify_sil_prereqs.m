function result = verify_sil_prereqs(modelName, codeGenFolder, cacheFolder)
%VERIFY_SIL_PREREQS SIL 실행 전제조건 검사: 라이선스/컴파일러/생성코드 존재.
%   result = verify_sil_prereqs('ASW_LowbeamController', 'C:/Proj', 'C:/.../TestArtifacts/ASW_.../.cache')
%
%   - codeGenFolder: 생성 코드가 있는 프로젝트 루트 (이 아래에서 <모델>_*_rtw 탐색)
%   - cacheFolder:   SIL 빌드 캐시 폴더 (모델 폴더 밖, 쓰기 가능)
%
%   주의: 이 함수는 검사만 한다. 코드 생성/빌드는 절대 수행하지 않는다.
%   체크섬 불일치는 실제 SIL 실행 시점에 감지될 수 있으며, 그 경우에도 STOP이 정책이다.

result = struct('status','error','message','','checks',struct());
try
    c = struct();

    % 1. 라이선스
    c.license_simulink_test  = license('test','SIMULINK_TEST') == 1;
    c.license_embedded_coder = license('test','RTW_Embedded_Coder') == 1;

    % 2. C 컴파일러
    cc = mex.getCompilerConfigurations('C','Selected');
    c.compiler_configured = ~isempty(cc);
    if c.compiler_configured
        c.compiler_name = cc(1).Name;
    else
        c.compiler_name = '';
    end

    % 3. 생성 코드 존재 (<모델>_ert_rtw / <모델>_autosar_rtw 등)
    c.codegen_folder_exists = isfolder(codeGenFolder);
    c.rtw_folder = '';
    c.codegen_found = false;
    if c.codegen_folder_exists
        hits = [dir(fullfile(codeGenFolder,'**',[modelName '_*rtw'])); ...
                dir(fullfile(codeGenFolder,[modelName '_*rtw']))];
        hits = hits([hits.isdir]);
        if ~isempty(hits)
            c.rtw_folder = fullfile(hits(1).folder, hits(1).name);
            srcs = dir(fullfile(c.rtw_folder,'*.c'));
            c.codegen_found = ~isempty(srcs);
        end
    end

    % 4. 기존 코드 연결 설정 (SIL이 기존 생성 코드를 찾도록)
    if ~isfolder(cacheFolder), mkdir(cacheFolder); end
    Simulink.fileGenControl('set', ...
        'CodeGenFolder', codeGenFolder, ...
        'CacheFolder',   cacheFolder, ...
        'createDir', true);
    c.filegen_configured = true;

    result.checks = c;
    failed = {};
    if ~c.license_simulink_test,  failed{end+1} = 'Simulink Test 라이선스 없음'; end
    if ~c.license_embedded_coder, failed{end+1} = 'Embedded Coder 라이선스 없음'; end
    if ~c.compiler_configured,    failed{end+1} = 'C 컴파일러 미설정 (mex -setup C 필요)'; end
    if ~c.codegen_found,          failed{end+1} = sprintf('생성 코드를 찾지 못함: %s 아래 %s_*rtw', codeGenFolder, modelName); end

    if isempty(failed)
        result.status = 'ok';
        result.message = 'SIL 전제조건 모두 충족';
    else
        result.status = 'error';
        result.message = strjoin(failed, ' | ');
    end
catch ME
    result.status = 'error';
    result.message = ME.message;
end

txt = jsonencode(result, 'PrettyPrint', true);
fprintf('===RESULT_JSON_BEGIN===\n%s\n===RESULT_JSON_END===\n', txt);
end
