classdef TimeSeries < ni.reference.dataset.Dataset
	properties (Access = public, Dependent)
		numFrames(1,1)			double {mustBeInteger, mustBePositive}
		startFrames(1,1)		double {mustBeInteger, mustBeNonnegative}
		repetitionTime(1,1)		double {mustBeFinite, mustBePositive}
		echoTime(1,1)			double {mustBeFinite, mustBePositive}
		protocol				{mustBeFunctionHandleOrProtocol}
	end

	properties (Access = private)
		prNumFrames				= NaN
		prStartFrames			= 0
		prRepetitionTime		= NaN
		prEchoTime				= NaN
		prDatasetRef			= []
		prProtocol				= ni.glm.fmri.Protocol.empty
	end

	properties (Access = private, Transient)
		datasetSpecified		= false
		datasetCache			= []
	end

	methods
		function this = TimeSeries (data, name, arg)
			arguments
				data					{mustBeA(data, ["char","cell","string","ni.dataset.Dataset","ni.image.ImageFile","ni.reference.File"])} = string.empty
				name(1,1)				string = string(missing)
				arg.numFrames(1,1)		double {mustBeInteger, mustBePositive}
				arg.startFrames(1,1)	double {mustBeInteger, mustBeNonnegative}
				arg.repetitionTime(1,1)	double {mustBeFinite, mustBePositive}
				arg.echoTime(1,1)		double {mustBeFinite, mustBePositive}
				arg.protocol			{mustBeFunctionHandleOrProtocol}
				arg.hasVolumes(1,1)		logical = true
				arg.hasSurfaces(1,1)	logical = false
				arg.hasParcels(1,1)		logical = false
			end

			this = this@ni.reference.dataset.Dataset(ni.types.DatasetType.TimeSeries, data, name, ...
				'hasVolumes',	arg.hasVolumes, ...
				'hasSurfaces',	arg.hasSurfaces);
			this.scanType = ni.types.ScanType.Func;
			this.datasetSpecified = isa(data, 'ni.dataset.Dataset');
			if this.datasetSpecified
				this.prNumFrames = data.rows.numPoints;
				this.prRepetitionTime = data.rows.step;
			end
			if isfield(arg, 'numFrames')
				this.numFrames = arg.numFrames;
			end
			if isfield(arg, 'startFrames')
				this.startFrames = arg.startFrames;
			end
			if isfield(arg, 'repetitionTime')
				this.repetitionTime = arg.repetitionTime;
			end
			if isfield(arg, 'echoTime')
				this.echoTime = arg.echoTime;
			end
			if isfield(arg, 'protocol')
				this.protocol = arg.protocol;
			else
				this.protocol = ni.glm.fmri.Protocol;
			end
		end

		function numFrames = get.numFrames (this)
			if isnan(this.prNumFrames)
				D = getDataset(this);
				this.prNumFrames = D.rows.numPoints + this.prStartFrames;
			end
			numFrames = this.prNumFrames;
		end

		function set.numFrames (this, numFrames)
			if isnan(this.prNumFrames)
				prot = this.protocol;
				if ~isempty(prot)
					prot.regressor.numObservations = numFrames;
					prot.confound.numObservations = numFrames;
					this.prProtocol = prot;
				end
				this.prNumFrames = numFrames;
			elseif numFrames ~= this.prNumFrames
				error('The desired number of frames (%d) conflicts with the number of frames in the dataset (%d).', ...
					numFrames, this.prNumFrames);
			end
		end

		function startFrames = get.startFrames (this)
			startFrames = this.prStartFrames;
		end

		function set.startFrames (this, startFrames)
			if startFrames ~= this.prStartFrames
				if ~isnan(this.prNumFrames)
					mustBeLessThan(startFrames, this.prNumFrames);
				end
				this.prStartFrames = startFrames;
				onFlush(this);
			end
		end

		function repetitionTime = get.repetitionTime (this)
			if isnan(this.prRepetitionTime)
				D = getDataset(this);
				this.prRepetitionTime = D.rows.step;
			end
			repetitionTime = this.prRepetitionTime;
		end

		function set.repetitionTime (this, repetitionTime)
			if isnan(this.prRepetitionTime)
				this.prRepetitionTime = repetitionTime;
			elseif repetitionTime ~= this.prRepetitionTime
				error('The desired TR (%f) conflicts with the TR in the dataset (%f).', repetitionTime, this.prRepetitionTime);
			end
		end

		function echoTime = get.echoTime (this)
			echoTime = this.prEchoTime;
		end

		function set.echoTime (this, echoTime)
			this.prEchoTime = echoTime;
		end

		function protocol = get.protocol (this)
			if isa(this.prProtocol, 'function_handle')
				prot = this.prProtocol();
				if ~isa(prot, 'ni.glm.fmri.Protocol') || ~isscalar(prot)
					prot = ni.glm.fmri.Protocol.empty;
				end
				this.prProtocol = prot;
			end
			protocol = this.prProtocol;
			if ~isempty(protocol)
				protocol.name = this.name;
				if this.prStartFrames > 0
					protocol.onset = protocol.onset - this.repetitionTime * this.prStartFrames;
					if ~isempty(protocol.regressor.table)
						protocol.regressor.table(1:this.prStartFrames,:) = [];
					end
					if ~isempty(protocol.confound.table)
						protocol.confound.table(1:this.prStartFrames,:) = [];
					end
				end
			end
		end

		function set.protocol (this, protocol)
			if ~isempty(protocol) && isa(protocol, 'ni.glm.fmri.Protocol') && ~isnan(this.prNumFrames)
				protocol.regressor.numObservations = this.numFrames;
				protocol.confound.numObservations = this.numFrames;
			end
			this.prProtocol = protocol;
		end

		function P = paradigm (this, varargin)
			ni.internal.require("ni.glm.fmri.buildParadigm", "BIL Neuroimaging Analysis Toolbox");
			P = ni.glm.fmri.buildParadigm([this.protocol], varargin{:});
		end

		function G = glm (this, varargin)
			%  G = GLM(TIMESERIES, 'Property', VALUE, 'Property', VALUE, ...) builds
			%  a first-level fMRI GLM G from an array of TimeSeries objects. G will
			%  be a ni.glm.fmri.FmriGlm object.
			%
			%  Property-value pairs allow to customize the GLM as follows:
			%
			%    trialTypeColumn   column (or set of columns) of the event file to
			%                      be used to define the trial type, instead of the
			%                      default "trial_type" column
			%
			%    includeConditions list of trial types to selectively include into
			%                      the model (by default, all trial types are included)
			%
			%    excludeConditions list of trials types not to be modeled (e.g,
			%                      ["rest", "null", "baseline"])
			%
			%    includeParameters list of parametric modulators to be modeled (by
			%                      default, no parametric modulation is added)
			%
			%    includeRegressors list of regressors to be modeled (by default, no
			%                      regressors are modeled)
			%
			%    includeConfounds  list of confounds to be modeled (confounds are
			%                      the same as regressors, but are treated as
			%                      predictors of no interest; by default, no
			%                      confounds are added to the model, but see the
			%                      following options for alternative ways of easily
			%                      including commonly used confounds)
			%
			%    globalSignal      an array of strings specifying how to model
			%                      global signal confounds (must be a combination of
			%                      "global","csf","white_matter","derivative1","power2")
			%
			%    motionParameters  an array of strings specifying how to model head
			%                      motion confounds (must be a combination of
			%                      "simple","derivative1","power2")
			%
			%    compcorNum        number of CompCor components to model (default: 0)
			%
			%    compcorType       type of CompCor components to model ("temporal"
			%                      or "anatomical")
			%
			%    icaDenoising      type of ICA denoising to apply ("none",
			%                      "aggressive", or "nonaggressive")
			%
			%    customizeProtocol an optional handle to a function to furtherly
			%                      customize the protocol: the function will be
			%                      called once for each scan and given the protocol
			%                      as its only input parameter,
			%                      and must return the transformed protocol
			%
			%    smoothing         smoothing to be applied (FWHM in mm, defaults to
			%                      4 mm)
			%
			%    lowpassFilter     low-pass filter (cut-off in seconds)
			%
			%    highpassFilter    high-pass filter (cut-off in seconds)
			%
			%    basisFunction     basis function to model conditions (either
			%                      "CanonicalHRF", or a ni.glm.bf.BasisFunction
			%                      object)
			%
			%    serialCorrelation temporal autocorrelation model: "none", "FAST",
			%                      "AR(1)" (default)
			%
			%    scanSpecificEffects whether experimental conditions are
			%	                     modelled separately for each scan
			%                        (default: true)
			%
			%    contrast          an array of strings each defining a contrast (see
			%                      ni.glm.contrast.define for details on the syntax)

			ni.internal.require("ni.glm.fmri.buildGlm", "BIL Neuroimaging Analysis Toolbox");
			G = ni.glm.fmri.buildGlm(this, varargin{:});
		end

		function P = drawProtocol (this, parent, arg, args)
			arguments
				this(1,:)			ni.reference.dataset.TimeSeries
				parent(1,1)			{mustBeA(parent, ["matlab.graphics.axis.Axes","matlab.ui.control.UIAxes"])} = gca
				arg.condition(1,:)	string {mustBeNonzeroLengthText}
				arg.color
				args.?matlab.graphics.primitive.Patch
			end

			arg.duration = [this.repetitionTime] .* ([this.numFrames] - [this.startFrames]);
			arg = namedargs2cell(arg);
			args = namedargs2cell(args);
			P = draw([this.protocol], parent, arg{:}, args{:});
		end
	end

	methods (Access = protected)
		function dataset = onLoad (this, dataset)
			this.prNumFrames = dataset.rows.numPoints;
			this.prRepetitionTime = dataset.rows.step;
			if this.prStartFrames > 0
				dataset = extract(dataset, 'Rows', (this.prStartFrames+1):this.prNumFrames);
			end
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (serializationInfo)
	serializationInfo.CapitalizeXmlNodeNames = true;
	serializationInfo.BeforeEncoding = @beforeEncoding;
	serializationInfo.AfterDecoding = @afterDecoding;
	serializationInfo.Property("startFrames").Optional = true;
	serializationInfo.Property("repetitionTime").Optional = true;
	serializationInfo.Property("echoTime").Optional = true;
end

function obj = beforeEncoding (this, ~)
	obj.numFrames = this.numFrames;
	if this.startFrames > 0
		obj.startFrames = this.startFrames;
	end
	if ~isnan(this.repetitionTime)
		obj.repetitionTime = this.repetitionTime;
	end
	if ~isnan(this.echoTime)
		obj.echoTime = this.echoTime;
	end
	if ~ismissing(this.name)
		P = this.protocol;
		if ~isempty(P)
			[trials, regressors, confounds] = saveall(P, folder);
			if ~ismissing(trials)
				obj.trials = trials;
			end
			if ~ismissing(regressors)
				obj.regressors = regressors;
			end
			if ~ismissing(confounds)
				obj.confounds = confounds;
			end
		end
	end
end

function this = afterDecoding (this, decoder)
	P = ni.glm.fmri.Protocol;
	if isfield(decoder.Properties, 'trials')
		P.trialtable = fullfile(folder, decoder.Properties.trials);
	end
	if isfield(decoder.Properties, 'regressors')
		P.regressor = fullfile(folder, decoder.Properties.regressors);
	end
	if isfield(decoder.Properties, 'confounds')
		P.confound = fullfile(folder, decoder.Properties.confounds);
	end
	this.protocol = P;
end

function mustBeFunctionHandleOrProtocol (obj)
	try
		mustBeFunctionHandle(obj);
	catch
		mustBeProtocol(obj);
	end
end

function obj = mustBeFunctionHandle (obj)
	arguments
		obj(1,1)	function_handle
	end
end

function obj = mustBeProtocol (obj)
	arguments
		obj			ni.glm.fmri.Protocol {mustBeScalarOrEmpty}
	end
end
