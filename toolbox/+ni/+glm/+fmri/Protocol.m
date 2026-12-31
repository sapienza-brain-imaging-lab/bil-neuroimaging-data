classdef Protocol < ni.glm.fmri.TrialList
	properties
		regressor(1,1)	ni.glm.fmri.RegressorTable
		confound(1,1)	ni.glm.fmri.RegressorTable
	end
	
	properties (Hidden, Transient)
		seed(1,1)		ni.glm.fmri.RegressorTable
	end

	methods
		function this = Protocol (trial, regressor, confound)
			if nargin < 1
				trial = {};
			elseif isa(trial, 'ni.glm.fmri.TrialList')
				if isempty(trial)
					trial = {};
				else
					trials = {trial.trialTable};
					trial = trials(1);
				end
			elseif istable(trial)
				trial = {trial};
			else
				trial = {mustBeString(trial)};
			end
			this = this@ni.glm.fmri.TrialList(trial{:});
			if isempty(trial)
				this.name = "Protocol";
			end

			if nargin > 1 && ~isempty(regressor)
				if isa(regressor, 'ni.glm.fmri.RegressorTable')
					this.regressor = regressor;
				else
					this.regressor = ni.glm.fmri.RegressorTable(regressor);
				end
			end
			if nargin > 2 && ~isempty(confound)
				if isa(confound, 'ni.glm.fmri.RegressorTable')
					this.confound = confound;
				else
					this.confound = ni.glm.fmri.RegressorTable(confound);
				end
			end
		end

		function P = paradigm (this, varargin)
			ni.internal.require("ni.glm.fmri.buildParadigm", "BIL Neuroimaging Analysis Toolbox");
			P = ni.glm.fmri.buildParadigm(this, varargin{:});
		end

		function [trials, regressors, confounds] = saveall (this, folder)
			arguments
				this(1,1)		ni.glm.fmri.Protocol
				folder(1,1)		string {mustBeFolder}
			end

			if isempty(this.trialTable)
				trials = string(missing);
			else
				trials = this.name + "_trials.tsv";
				save(this, fullfile(folder, trials));
			end
			if isempty(this.regressor.table)
				regressors = string(missing);
			else
				regressors = this.name + "_regressors.tsv";
				save(this.regressor, fullfile(folder, regressors));
			end
			if isempty(this.confound.table)
				confounds = string(missing);
			else
				confounds = this.name + "_confounds.tsv";
				save(this.confound, fullfile(folder, confounds));
			end
		end

		function P = draw (this, parent, arg, args)
			arguments
				this(1,:)			ni.glm.fmri.Protocol
				parent(1,1)			{mustBeA(parent, ["matlab.graphics.axis.Axes","matlab.ui.control.UIAxes"])} = gca
				arg.condition(1,:)	string {mustBeNonzeroLengthText}
				arg.duration(1,:)	double {mustBeReal, mustBeNonnegative, mustBeFinite}
				arg.color			= []
				args.?matlab.graphics.primitive.Patch
			end

			ni.internal.require("ui.util.rectangle", "UI Utilities");
			P = matlab.graphics.primitive.Patch.empty;
			if isempty(this)
				return;
			end

			T = {this.trialTable};
			if isfield(arg, 'duration')
				assert(length(arg.duration) == length(this), 'Matrix dimensions must agree.');
				offset = cumsum(arg.duration);
				for i=2:length(this)
					T{i}.onset = T{i}.onset + offset(i-1);
				end
			end
			T = cat(1, T{:});

			rect = zeros(height(T), 4);
			rect(:,1) = T.onset;
			rect(:,2) = -10;
			rect(:,3) = T.duration;
			rect(:,4) = 20;

			if ~isfield(arg, 'condition')
				arg.condition = unique(T.trial_type, 'stable');
			end
			arg.color = ui.util.defaultColors(length(arg.condition), arg.color);
			args = namedargs2cell(args);

			[~,idx] = ismember(T.trial_type, arg.condition);
			for i=1:length(arg.condition)
				P(i) = ui.util.rectangle(rect(idx==i,:), parent, ...
					'EdgeColor',	'none', ...
					'FaceAlpha',	0.6, ...
					args{:}, ...
					'DisplayName',	arg.condition(i), ...
					'FaceColor',	arg.color(i,:));
			end
		end
	end
end

function val = mustBeString (val)
	arguments
		val(:,1)	string
	end
end
