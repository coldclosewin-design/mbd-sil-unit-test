function summary = export_results(modelName, runDir, matlabVersionStr)
%EXPORT_RESULTS 런 폴더의 TC별 verdict JSON을 집계하여 run_summary.json 생성.
%   summary = export_results('ASW_LowbeamController','C:/.../04_results/2026-06-12_1430', version)
%
%   runDir 폴더명이 런 ID로 사용된다. mode 필드는 MIL 확장을 대비해 명시적으로 기록.

summary = struct('status','error','message','');
try
    [~, runId] = fileparts(runDir);
    files = dir(fullfile(runDir, 'TC_*_verdict.json'));
    if isempty(files)
        error('verdict JSON이 없음: %s', runDir);
    end

    tcs = struct('tcId',{},'verdict',{},'message',{},'failSignals',{});
    nPass = 0; nFail = 0; nError = 0;
    for i = 1:numel(files)
        raw = fileread(fullfile(files(i).folder, files(i).name));
        v = jsondecode(raw);
        t = struct('tcId', v.tcId, 'verdict', v.verdict, ...
                   'message', v.message, 'failSignals', {{}});
        if isfield(v,'signals') && ~isempty(v.signals)
            sigs = v.signals;
            for s = 1:numel(sigs)
                if ~strcmp(sigs(s).verdict,'PASS')
                    t.failSignals{end+1} = sprintf('%s (%s, maxErr=%g)', ...
                        sigs(s).name, sigs(s).verdict, sigs(s).maxError);
                end
            end
        end
        switch v.verdict
            case 'PASS',  nPass = nPass + 1;
            case 'FAIL',  nFail = nFail + 1;
            otherwise,    nError = nError + 1;
        end
        tcs(end+1) = t; %#ok<AGROW>
    end

    summary.status = 'ok';
    summary.model = modelName;
    summary.mode = 'SIL';
    summary.runId = runId;
    summary.matlabVersion = matlabVersionStr;
    summary.total = numel(tcs);
    summary.pass = nPass;
    summary.fail = nFail;
    summary.error = nError;
    summary.testcases = tcs;
catch ME
    summary.status = 'error';
    summary.message = ME.message;
end

txt = jsonencode(summary, 'PrettyPrint', true);
if strcmp(summary.status,'ok')
    fid = fopen(fullfile(runDir,'run_summary.json'),'w');
    if fid > 0, fwrite(fid, txt); fclose(fid); end
end
fprintf('===RESULT_JSON_BEGIN===\n%s\n===RESULT_JSON_END===\n', txt);
end
