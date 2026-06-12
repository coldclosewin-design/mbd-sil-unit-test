function cmp = compare_tolerance(youtDataset, tGrid, expSpec)
%COMPARE_TOLERANCE 허용오차 기반 신호 비교 — 이 스킬의 유일한 판정 권위.
%   cmp = compare_tolerance(out.yout, tGrid, expSpec)
%
%   expSpec: struct array — .name (Outport 이름, 버스 leaf는 dot-notation),
%            .values (기대값, tGrid와 같은 길이), .absTol, .relTol
%
%   판정: 모든 샘플에서 |actual - expected| <= absTol + relTol*|expected| 이면 PASS.
%   실제 출력은 tGrid에 zoh로 리샘플 후 비교한다.
%
%   반환: cmp.signals(i) — name, verdict(PASS/FAIL/NOT_FOUND), maxError,
%         firstFailTime, failCount, actual, expected, sampleOk

signals = struct('name',{},'verdict',{},'maxError',{},'firstFailTime',{}, ...
                 'failCount',{},'actual',{},'expected',{},'sampleOk',{});
for i = 1:numel(expSpec)
    sp = expSpec(i);
    sg = struct('name', sp.name, 'verdict','NOT_FOUND', 'maxError', NaN, ...
                'firstFailTime', NaN, 'failCount', NaN, ...
                'actual', [], 'expected', sp.values(:), 'sampleOk', []);
    ts = find_signal(youtDataset, sp.name);
    if isempty(ts)
        signals(end+1) = sg; %#ok<AGROW>
        continue;
    end
    ts = resample(ts, tGrid, 'zoh');
    act = double(squeeze(ts.Data));
    act = act(:);
    expv = double(sp.values(:));

    err = abs(act - expv);
    tol = sp.absTol + sp.relTol .* abs(expv);
    ok = err <= tol;

    sg.actual = act;
    sg.sampleOk = ok;
    sg.maxError = max(err);
    sg.failCount = sum(~ok);
    if all(ok)
        sg.verdict = 'PASS';
    else
        sg.verdict = 'FAIL';
        sg.firstFailTime = tGrid(find(~ok, 1));
    end
    signals(end+1) = sg; %#ok<AGROW>
end
cmp = struct('signals', signals);
end

function ts = find_signal(ds, name)
% Dataset에서 이름으로 timeseries 추출. 버스 leaf는 'Root.Sub.Leaf' 경로 탐색.
ts = [];
parts = split(string(name), '.');
rootName = char(parts(1));
elem = [];
for k = 1:ds.numElements
    e = ds{k};
    if strcmp(e.Name, rootName)
        elem = e; break;
    end
end
if isempty(elem)
    % 이름 미설정 출력 대비: 'SignalName' 또는 블록경로 말단으로도 시도
    for k = 1:ds.numElements
        e = ds{k};
        if endsWith(string(e.BlockPath.getBlock(1)), "/" + rootName)
            elem = e; break;
        end
    end
end
if isempty(elem), return; end

v = elem.Values;
for p = 2:numel(parts)
    f = char(parts(p));
    if isstruct(v) && isfield(v, f)
        v = v.(f);
    else
        return; % leaf 경로 불일치
    end
end
if isa(v,'timeseries')
    ts = v;
end
end
