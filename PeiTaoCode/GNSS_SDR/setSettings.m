function varargout = setSettings(varargin)
% SETSETTINGS M-file for setSettings.fig
%      SETSETTINGS, by itself, creates a new SETSETTINGS or raises the existing
%      singleton*.
%
%      H = SETSETTINGS returns the handle to a new SETSETTINGS or the handle to
%      the existing singleton*.
%
%      SETSETTINGS('CALLBACK',hObject,eventData,handles,...) calls the local
%      function named CALLBACK in SETSETTINGS.M with the given input arguments.
%
%      SETSETTINGS('P8roperty','Value',...) creates a new SETSETTINGS or raises the
%      existing singleton*.  Starting from the left, property value pairs are
%      applied to the GUI before setSettings_OpeningFunction gets called.  An
%      unrecognized property name or invalid value makes property application
%      stop.  All inputs are passed to setSettings_OpeningFcn via varargin.
%
%      *See GUI Options on GUIDE's Tools menu.  Choose "GUI allows only one
%      instance to run (singleton)".
%
% See also: GUIDE, GUIDATA, GUIHANDLES

% Edit the above text to modify the response to help setSettings

% Last Modified by GUIDE v2.5 02-Aug-2006 10:33:09

% --- Begin initialization code - DO NOT EDIT ---
% --- 初始化代码开始 - 请勿编辑 ---
% 这是由MATLAB GUIDE自动生成的代码，用于初始化GUI
gui_Singleton = 1;
gui_State = struct('gui_Name',       mfilename, ...
    'gui_Singleton',  gui_Singleton, ...
    'gui_OpeningFcn', @setSettings_OpeningFcn, ...
    'gui_OutputFcn',  @setSettings_OutputFcn, ...
    'gui_LayoutFcn',  [] , ...
    'gui_Callback',   []);
if nargin && ischar(varargin{1})
    gui_State.gui_Callback = str2func(varargin{1});
end

if nargout
    [varargout{1:nargout}] = gui_mainfcn(gui_State, varargin{:});
else
    gui_mainfcn(gui_State, varargin{:});
end
% --- End initialization code - DO NOT EDIT ---
% --- 初始化代码结束 - 请勿编辑 ---


% --- Executes just before setSettings is made visible.
% --- 在setSettings界面变为可见之前执行。
function setSettings_OpeningFcn(hObject, eventdata, handles, varargin)
% This function has no output args, see OutputFcn.
% hObject    handle to figure (图形窗口句柄)
% eventdata  reserved - to be defined in a future version of MATLAB (MATLAB保留参数)
% handles    structure with handles and user data (see GUIDATA) (包含句柄和用户数据的结构体)
% varargin   command line arguments to setSettings (see VARARGIN) (命令行输入参数)

%--- 尝试从MATLAB基础工作区读取名为 "settings" 的变量 ---
try
    handles.settings = evalin('base', 'settings');
catch
    %--- 如果读取失败（例如变量不存在），则创建一个新的默认设置结构体 ---
    handles.settings = initSettings();
end

%--- 将设置加载到GUI界面上进行显示 ---
loadSettings(handles);

% 为setSettings选择默认的命令行输出
handles.output = hObject;

% 更新句柄结构体
guidata(hObject, handles);

% UIWAIT makes setSettings wait for user response (see UIRESUME)
% uiwait(handles.figure1);


% --- Outputs from this function are returned to the command line.
% --- 此函数的输出会返回到命令行。
function varargout = setSettings_OutputFcn(hObject, eventdata, handles)
% varargout  cell array for returning output args (see VARARGOUT);
% hObject    handle to figure
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)

% 从句柄结构体中获取默认的命令行输出
varargout{1} = handles.output;

%### Callback functions ###################################################
%### 回调函数 #############################################################

% --- Executes during object creation, after setting all properties.
% --- 在对象创建期间，设置完所有属性后执行。
function edit_CreateFcn(hObject, eventdata, handles)
% hObject    handle to edit (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    empty - handles not created until after all CreateFcns called

% 提示：在Windows上，编辑控件通常有白色背景。
%       参考 ISPC 和 COMPUTER。
if ispc && isequal(get(hObject,'BackgroundColor'), ...
        get(0,'defaultUicontrolBackgroundColor'))
    set(hObject,'BackgroundColor','white');
end


function edit_Callback(hObject, eventdata, handles)
% hObject    handle to edit (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)

% 提示: get(hObject,'String') 返回编辑框内容为文本
%        str2double(get(hObject,'String')) 返回编辑框内容为浮点数

%--- 只要有任何输入事件，就启用“应用”按钮 ---
set(handles.pushbuttonApply, 'Enable', 'on');


% --- Executes on button press in any checkbox.
% --- 在任何复选框被点击时执行。
function checkbox_Callback(hObject, eventdata, handles)
% hObject    handle to PRN1checkbox (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)
% 提示: get(hObject,'Value') 返回复选框的切换状态

%--- 只要有任何输入事件，就启用“应用”按钮 ---
set(handles.pushbuttonApply, 'Enable', 'on');

% --- Executes on button press in applybutton.
% --- 在“应用”按钮被点击时执行。
function pushbuttonApply_Callback(hObject, eventdata, handles)
% hObject    handle to applybutton (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)

%--- 尝试从GUI的输入字段中读取数值 ---
[settings, error] = saveSettings(handles);

%--- 如果没有错误发生...
if error == 0  
    %--- 将更新后的设置保存到MATLAB主工作区 ---
    assignin('base', 'settings', settings);
        
    % 关闭“应用”按钮，表示更改已保存
    set(hObject, 'Enable', 'off');
end

% --- Executes on button press in resetbutton.
% --- 在“重置”按钮被点击时执行。
function pushbuttonReset_Callback(hObject, eventdata, handles)
% hObject    handle to resetbutton (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)

%--- 再次尝试从MATLAB基础工作区读取 "settings" 变量 ---
% (这会丢弃当前在GUI上未应用的更改)
try
    handles.settings = evalin('base', 'settings');
catch
    %--- 如果读取失败，则创建一个新的默认设置结构体 ---
    handles.settings = initSettings();
end
    
%--- 将这些设置重新加载到GUI界面上 ---
loadSettings(handles);

%--- 在GUI数据结构中保存更改 ---
guidata(hObject, handles);

%--- 关闭“应用”按钮，因为界面已恢复到已保存状态 ---
set(handles.pushbuttonApply, 'Enable', 'off');

%@@@ Function reads values from the GUI and updates the settings structure
%@@@ 函数：从GUI读取值并更新settings结构体
function [settings, error] = saveSettings(handles)
settings = handles.settings;
error = 0; % 初始状态，无错误

try
    %请阅读Matlab关于TRY, CATCH, ERROR命令的帮助文档以获取更多细节。
    
    %--- 信号属性相关字段 ---
    settings.fileName           = get(handles.editFileName, 'String');
    settings.numberOfChannels   = edit2double(handles.editNumberOfChannels);
    settings.msToProcess        = edit2double(handles.editMsToProcess);    
    settings.skipNumberOfBytes   = edit2double(handles.editSkipNumberOfBytes);
    settings.IF                 = edit2double(handles.editIF);
    settings.samplingFreq       = edit2double(handles.editSamplingFreq);
    settings.dataType           = get(handles.editDataType, 'String');

    %--- 卫星PRN号 ---
    for PRN = 1:32
        % 如果复选框被选中
        if getCheckbox(getfield(handles, ['checkboxPRN', num2str(PRN)])) == 1
            
            % 将该卫星号加入到捕获列表中
            settings.acqSatelliteList = ...
                                    union(settings.acqSatelliteList, PRN);
        else
            % 将该卫星号从捕获列表中移除
            settings.acqSatelliteList = ...
                                  setdiff(settings.acqSatelliteList, PRN);
        end
    end

    %--- 捕获参数 ---
    settings.acqSearchBand     = edit2double(handles.editAcqSearchBand);
    settings.acqThreshold      = edit2double(handles.editAcqThreshold);
    settings.skipAcquisition   = getCheckbox(handles.checkboxSkipAcquisition);    
    
    %--- 跟踪参数 ---
    settings.dllCorrelatorSpacing = edit2double(handles.editDllCorrelatorSpacing);
    settings.dllDampingRatio   = edit2double(handles.editDllDampingRatio);
    settings.dllNoiseBandwidth = edit2double(handles.editDllNoiseBandwidth);
    settings.pllDampingRatio   = edit2double(handles.editPllDampingRatio);
    settings.pllNoiseBandwidth = edit2double(handles.editPllNoiseBandwidth);
       
    %--- 导航解算参数 ---
    settings.elevationMask      = edit2double(handles.editElevationMask);
    settings.navSolPeriod       = edit2double(handles.editNavSolPeriod);
    settings.useTropCorr        = getCheckbox(handles.checkboxUseTropCorr);
    settings.truePosition.E     = edit2double(handles.editUtmE);
    settings.truePosition.N     = edit2double(handles.editUtmN);
    settings.truePosition.U     = edit2double(handles.editUtmU);
    
    %--- 绘图选项 ---    
    settings.plotTracking       = getCheckbox(handles.checkboxPlotTracking);

catch
    %请阅读Matlab关于TRY, CATCH, ERROR命令的帮助文档以获取更多细节。
    
    %--- 读取错误信息 ---
    e = lasterror;
    
    %如果这个错误是由无效输入引起的
    if strcmp(e.identifier, 'setSettings:badInput')
        % 那么不保存设置，返回一个错误指示
        error = 1;
    else
        % 不是我们预期的错误，这个错误必须在系统中被处理/报告
        rethrow(e);
    end    
end

%@@@ Function loads the settings into the GUI @@@@@@@@@@@@@@@@@@@@@@@@@@@@@
%@@@ 函数：将设置加载到GUI界面中
function loadSettings(handles)

%--- 信号属性相关字段 ---
set(handles.editFileName, 'String', handles.settings.fileName);
set(handles.editNumberOfChannels, 'String', num2str(handles.settings.numberOfChannels));
set(handles.editSkipNumberOfBytes, 'String', num2str(handles.settings.skipNumberOfBytes));
set(handles.editMsToProcess, 'String', num2str(handles.settings.msToProcess));
set(handles.editIF, 'String', num2str(handles.settings.IF));
set(handles.editSamplingFreq, 'String', num2str(handles.settings.samplingFreq ));
set(handles.editDataType, 'String', handles.settings.dataType);

%--- 卫星PRN号 ---
for PRN = 1:32
    % 如果这个PRN号在列表中
    if ismember(PRN, handles.settings.acqSatelliteList)
        % 那么将对应的复选框设为“选中”状态
        setCheckbox(getfield(handles, ['checkboxPRN', num2str(PRN)]), 1);
    else
        % 否则设为“未选中”状态
        setCheckbox(getfield(handles, ['checkboxPRN', num2str(PRN)]), 0);
    end
end

%--- 捕获参数 ---
set(handles.editAcqSearchBand, 'String', num2str(handles.settings.acqSearchBand));
set(handles.editAcqThreshold, 'String', num2str(handles.settings.acqThreshold));
setCheckbox(handles.checkboxSkipAcquisition, handles.settings.skipAcquisition);

%--- 跟踪参数 ---
set(handles.editDllCorrelatorSpacing, 'String', num2str(handles.settings.dllCorrelatorSpacing));
set(handles.editDllDampingRatio, 'String', num2str(handles.settings.dllDampingRatio));
set(handles.editDllNoiseBandwidth, 'String', num2str(handles.settings.dllNoiseBandwidth));
set(handles.editPllDampingRatio, 'String', num2str(handles.settings.pllDampingRatio));
set(handles.editPllNoiseBandwidth, 'String', num2str(handles.settings.pllNoiseBandwidth));

%--- 导航解算参数 ---
set(handles.editElevationMask, 'String', num2str(handles.settings.elevationMask));
set(handles.editNavSolPeriod, 'String', num2str(handles.settings.navSolPeriod));
setCheckbox(handles.checkboxUseTropCorr, handles.settings.useTropCorr);
set(handles.editUtmE, 'String', num2str(handles.settings.truePosition.E));
set(handles.editUtmN, 'String', num2str(handles.settings.truePosition.N));
set(handles.editUtmU, 'String', num2str(handles.settings.truePosition.U));

%--- 绘图选项 ---
setCheckbox(handles.checkboxPlotTracking, handles.settings.plotTracking);

%@@@ Function reads current state of a checkbox "in the Matlab way" @@@@@@@
%@@@ 函数：以统一的方式读取复选框的当前状态
function value = getCheckbox(handle)

if (get(handle, 'Value') == get(handle,'Max'))
    % 如果Value属性等于Max属性，则复选框被选中
    value = 1;
else
    % 否则，复选框未被选中
    value = 0;
end

%@@@ Function sets checkbox state @@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
%@@@ 函数：设置复选框的状态
% 将 "Value" 变量设置为不等于 "Min" 或 "Max" 的数值会导致Matlab运行时错误。
function setCheckbox(handle, value)

if (value == 1)
    % “勾选”复选框
    set(handle, 'Value', get(handle,'Max'));
else
    % “取消勾选”复选框
    set(handle, 'Value', get(handle,'Min'));
end

%@@@ Function checks if the edit field contains a numeric value. If yes,
%then it converts string type value to double. @@@@@@@@@@@@@@@@@@@@@@@@@@@@
%@@@ 函数：检查编辑框是否包含数值。如果是，则将字符串类型的值转换为double。
function value = edit2double(handle)

%--- 尝试将输入字段中的字符串转换为double类型 ---
value = str2double(get(handle, 'String'));

% 如果不是一个数字（NaN），则处理这个不正确的输入 ---
if isnan(value) && ~strcmpi(get(handle, 'String'), 'NaN')
    %--- 构建消息文本 ---
    text = ['在字段 "', get(handle, 'UserData'), '" 中输入无效。您必须输入一个数值。'];
    
    % 在一个消息框中显示错误消息
    errordlg(text, '输入无效', 'modal');
    
    %--- 在这里停止代码执行并“抛出一个错误”。这个错误将被 "CATCH" 语句
    % “捕获”。代码执行将从 "CATCH" 语句处恢复。请阅读Matlab帮助文档
    % 获取关于TRY, CATCH和ERROR命令的更多细节。
    error('setSettings:badInput', text);
end


% --- Executes on button press in pushbuttonSelectDataFile.
% --- 在“选择数据文件”按钮被点击时执行。
function pushbuttonSelectDataFile_Callback(hObject, eventdata, handles)
% hObject    handle to pushbuttonSelectDataFile (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)

% 打开文件选择对话框，筛选.bin文件
[fileName, pathName] = uigetfile('*.bin', ...
                                 '选择数据文件...', ...
                                 get(handles.editFileName, 'String'));

% 如果用户没有取消选择
if (~isequal(fileName, 0) && ~isequal(pathName, 0))
    % 更新文件名编辑框的内容为完整路径
    set(handles.editFileName, 'String', fullfile(pathName, fileName));
    % 启用“应用”按钮，因为设置已更改
    set(handles.pushbuttonApply, 'Enable', 'on');    
end

% --- Executes on button press in pushbuttonProbeData.
% --- 在“探测数据”按钮被点击时执行。
function pushbuttonProbeData_Callback(hObject, eventdata, handles)
% hObject    handle to pushbuttonProbeData (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)

% 首先保存当前界面上的设置
[settings, error] = saveSettings(handles);

%--- 如果没有错误...
if error == 0
    try
        % 调用probeData函数（该函数未在此文件中定义）
        probeData(settings);
    catch
        % 如果probeData执行出错，则捕获并显示错误信息
        errStruct = lasterror;
        msgbox(errStruct.message, '错误', 'error');
    end
end


% --- Executes on button press in pushbuttonDefault.
% --- 在“默认”按钮被点击时执行。
function pushbuttonDefault_Callback(hObject, eventdata, handles)
% hObject    handle to pushbuttonDefault (see GCBO)
% eventdata  reserved - to be defined in a future version of MATLAB
% handles    structure with handles and user data (see GUIDATA)

% 调用initSettings()函数获取一套全新的默认设置
handles.settings = initSettings();

% 将这些默认设置加载到GUI界面
loadSettings(handles);

% 更新句柄结构体
guidata(hObject, handles);

% 启用“应用”按钮，因为用户可能想保存这些默认值
set(handles.pushbuttonApply, 'Enable', 'on');
