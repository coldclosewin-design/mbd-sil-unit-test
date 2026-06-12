function info = introspect_model(modelName, outJsonPath)
%INTROSPECT_MODEL 모델 I/O·샘플타임·버스·타겟 정보를 수집하여 JSON으로 출력.
%   info = introspect_model('ASW_LowbeamController', 'C:/.../model_interface.json')
%
%   - modelName: 모델 이름 (확장자 없이). 모델 폴더가 MATLAB 경로에 있어야 함.
%   - outJsonPath: 결과 JSON 저장 경로 (생략 가능, 문자열).
%   결과는 ===RESULT_JSON_BEGIN/END=== 센티넬 사이에도 출력된다.

if nargin < 2, outJsonPath = ''; end
info = struct('status','error','message','', 'model',modelName);
compiled = false;
try
    load_system(modelName);

    info.solverType = get_param(modelName,'SolverType');
    info.fixedStep  = get_param(modelName,'FixedStep');
    info.systemTargetFile = get_param(modelName,'SystemTargetFile');
    info.isAutosar  = contains(lower(info.systemTargetFile),'autosar');
    info.dataDictionary = get_param(modelName,'DataDictionary');

    % 컴파일 모드 진입 (term은 onCleanup으로 보장)
    feval(modelName,[],[],[],'compile');
    compiled = true;
    cleanupObj = onCleanup(@() terminate_if_compiled(modelName)); %#ok<NASGU>

    inBlks  = find_system(modelName,'SearchDepth',1,'BlockType','Inport');
    outBlks = find_system(modelName,'SearchDepth',1,'BlockType','Outport');

    info.inports  = collect_ports(inBlks,  modelName, info.dataDictionary);
    info.outports = collect_ports(outBlks, modelName, info.dataDictionary);

    % 멀티레이트 판별: 포트 샘플타임 중 고유한 양수 주기가 2개 이상
    rates = [];
    allPorts = [info.inports(:); info.outports(:)];
    for k = 1:numel(allPorts)
        st = allPorts(k).sampleTime;
        if ~isempty(st) && st(1) > 0
            rates(end+1) = st(1); %#ok<AGROW>
        end
    end
    info.multirate = numel(unique(rates)) > 1;
    if ~isempty(rates)
        info.fundamentalRate = min(unique(rates));
    else
        info.fundamentalRate = str2double(info.fixedStep);
    end

    info.status = 'ok';
catch ME
    info.status = 'error';
    info.message = ME.message;
end
if compiled
    terminate_if_compiled(modelName);
end

emit_json(info, outJsonPath);
end

function ports = collect_ports(blks, modelName, ddPath)
ports = struct('name',{},'dataType',{},'dimensions',{},'sampleTime',{},'isBus',{},'busLeaves',{});
for i = 1:numel(blks)
    b = blks{i};
    p = struct();
    p.name = get_param(b,'Name');
    dt = get_param(b,'CompiledPortDataTypes');
    dm = get_param(b,'CompiledPortDimensions');
    st = get_param(b,'CompiledSampleTime');
    % Inport는 Outport측, Outport는 Inport측 컴파일 정보를 가짐
    if strcmp(get_param(b,'BlockType'),'Inport')
        p.dataType = first_or_empty(dt.Outport);
        p.dimensions = dm.Outport;
    else
        p.dataType = first_or_empty(dt.Inport);
        p.dimensions = dm.Inport;
    end
    if iscell(st), st = st{1}; end
    p.sampleTime = st;

    typeStr = get_param(b,'OutDataTypeStr');
    p.isBus = startsWith(typeStr,'Bus:');
    p.busLeaves = {};
    if p.isBus
        busName = strtrim(extractAfter(typeStr,'Bus:'));
        p.busLeaves = resolve_bus_leaves(busName, p.name, ddPath, modelName);
    end
    ports(end+1) = p; %#ok<AGROW>
end
end

function leaves = resolve_bus_leaves(busName, prefix, ddPath, modelName)
% Simulink.Bus 객체를 base workspace 또는 데이터 딕셔너리에서 찾아 leaf를 dot-notation으로 평탄화
leaves = {};
busObj = [];
try
    if evalin('base', sprintf('exist(''%s'',''var'')', busName))
        busObj = evalin('base', busName);
    elseif ~isempty(ddPath)
        d = Simulink.data.dictionary.open(ddPath);
        sec = getSection(d,'Design Data');
        busObj = getValue(getEntry(sec, busName));
    end
catch
end
if isempty(busObj) || ~isa(busObj,'Simulink.Bus')
    leaves = {sprintf('%s.<unresolved bus: %s>', prefix, busName)};
    return;
end
for e = 1:numel(busObj.Elements)
    el = busObj.Elements(e);
    elType = el.DataType;
    elPath = [prefix '.' el.Name];
    if startsWith(elType,'Bus:')
        sub = resolve_bus_leaves(strtrim(extractAfter(elType,'Bus:')), elPath, ddPath, modelName);
        leaves = [leaves, sub]; %#ok<AGROW>
    else
        leaves{end+1} = sprintf('%s (%s)', elPath, elType); %#ok<AGROW>
    end
end
end

function v = first_or_empty(c)
if isempty(c), v = ''; elseif iscell(c), v = c{1}; else, v = c; end
end

function terminate_if_compiled(modelName)
try
    if strcmp(get_param(modelName,'SimulationStatus'),'paused') || ...
       strcmp(get_param(modelName,'SimulationStatus'),'initializing')
        feval(modelName,[],[],[],'term');
    end
catch
    try, feval(modelName,[],[],[],'term'); catch, end
end
end

function emit_json(s, outPath)
txt = jsonencode(s, 'PrettyPrint', true);
if ~isempty(outPath)
    fid = fopen(outPath,'w'); fwrite(fid, txt); fclose(fid);
end
fprintf('===RESULT_JSON_BEGIN===\n%s\n===RESULT_JSON_END===\n', txt);
end
