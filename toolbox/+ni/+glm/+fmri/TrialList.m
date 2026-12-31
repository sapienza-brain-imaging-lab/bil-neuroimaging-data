classdef TrialList
	properties (Access = public)
		name(1,1)				string = "TrialList"
	end
	
	properties (Access = public, Dependent)
		condition(1,:)			string
		parameter(1,:)			string
		trialType(:,1)			string
		onset(:,1)				double {mustBeReal, mustBeFinite}
		duration(:,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative}
		parameterValue(:,:)		double
		trialTable
		trialTypeColumn(1,:)	string {mustBeNonempty, mustBeNonzeroLengthText}
		resolution(1,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative}
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent)
		numConditions
		numParameters
		trialsPerCondition
		totTrials
		cb1Matrix
		cb1Error
	end
	
	properties (GetAccess = protected, SetAccess = private)
		prTrialTable		= table(string.empty, [], [], 'VariableNames', {'trial_type', 'onset', 'duration'})
		prLabel				= logical.empty
		prParameter			= logical.empty
		prTrialTypeColumn	= "trial_type"
		prResolution		= 0
	end
	
	methods
		function this = TrialList (trial, onset, duration, arg)
			% TrialList Create a trial list from scratch
			%
			% T = TrialList([K1, K2, ..., KN]) creates a random trial
			% schedule with N conditions, with K1 trials for condition 1,
			% K2 trials for condition2, etc.
			%
			% T = TrialList(NAME) creates a trial schedule with the
			% conditions whose names are passed in NAME.
			%
			% T = TrialList(TRIAL) creates a trial schedule from a
			% trial table, or from the name of a file containing a trial
			% table.
			%
			% T = TrialList(TRIALTYPE, ONSET, DURATION) creates a trial
			% schedule from type, onset, and duration vectors.
			
			arguments
				trial(:,:)					= []
				onset(:,1)					double {mustBeReal, mustBeFinite} = []
				duration(:,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = []
				arg.numTrials(:,1)			double {mustBeInteger, mustBePositive}
			end
			
			if nargin == 1 && ~isstring(trial)
				if isnumeric(trial)
					this = setupListWithNumericArg(this, trial);
				else
					try
						this.trialTable = trial;
					catch err
						if startsWith(err.identifier, 'trial.')
							throwAsCaller(err);
						else
							this = setupWithTrialTypes(this, trial);
						end
					end
				end
			elseif nargin > 1 || isstring(trial)
				if isfield(arg, 'numTrials')
					assert(length(arg.numTrials) == length(trial));
				else
					arg.numTrials = ones(size(trial));
				end
				this = setupWithTrialTypes(this, trial, arg.numTrials);
				if nargin > 1
					this.onset = onset;
				else
					this = randomizeSequence(this);
				end
				if nargin > 2
					this.duration = duration;
				end
			end
		end
		
		function condition = get.condition (this)
			condition = getConditions(this);
		end
		
		function parameter = get.parameter (this)
			parameter	= string(this.prTrialTable.Properties.VariableNames(this.prParameter));
		end
		
		function trialType = get.trialType (this)
			if isscalar(this.prTrialTypeColumn)
				trialType = this.prTrialTable.(this.prTrialTypeColumn);
			else
				trialType = join(table2array(this.prTrialTable(:, this.prTrialTypeColumn)), "");
			end
		end
		
		function onset = get.onset (this)
			onset = this.prTrialTable.onset;
		end
		
		function duration = get.duration (this)
			duration = this.prTrialTable.duration;
		end
		
		function parameterValue = get.parameterValue (this)
			parameterValue = table2array(this.prTrialTable(:, this.prParameter));
		end
		
		function trialTable = get.trialTable (this)
			trialTable = this.prTrialTable;
		end
		
		function trialTypeColumn = get.trialTypeColumn (this)
			trialTypeColumn = this.prTrialTypeColumn;
		end
		
		function resolution = get.resolution (this)
			resolution = this.prResolution;
		end
		
		function numConditions = get.numConditions (this)
			numConditions = length(getConditions(this));
		end
		
		function numParameters = get.numParameters (this)
			numParameters = sum(this.prParameter);
		end
		
		function trialsPerCondition = get.trialsPerCondition (this)
			[c,j] = getConditions(this);
			trialsPerCondition = accumarray(j, 1, [length(c),1])';
		end
		
		function totTrials = get.totTrials (this)
			totTrials = height(this.prTrialTable);
		end
		
		function this = set.condition (this, condition)
			if ~isscalar(this.prTrialTypeColumn)
				error('trial:condition', 'Cannot change condition names if the "trialTypeColumn" property does not contain a scalar value.');
			end
			[c,j] = getConditions(this);
			mustBeLong(condition, length(c));
			assert(length(unique(condition)) == this.numConditions, 'Condition names must be unique.');
			this.prTrialTable.(this.prTrialTypeColumn) = condition(j)';
		end
		
		function this = set.parameter (this, parameter)
			mustBeLong(parameter, sum(this.prParameter));
			assert(length(unique(parameter)) == length(parameter), 'Parameter names must be unique.');
			this.prTrialTable.Properties.VariableNames(this.prParameter) = cellstr(parameter);
		end
		
		function this = set.trialType (this, trialType)
			if ~isscalar(this.prTrialTypeColumn)
				error('trial:condition', 'Cannot change trial types if the "trialTypeColumn" property does not contain a scalar value.');
			end
			mustBeLong(trialType, height(this.prTrialTable));
			this.prTrialTable.(this.prTrialTypeColumn) = trialType;
		end
		
		function this = set.onset (this, onset)
			mustBeLong(onset, height(this.prTrialTable));
			if this.prResolution > 0
				onset = round(onset ./ this.prResolution) * this.prResolution;
			end
			this.prTrialTable.onset = onset;
		end
		
		function this = set.duration (this, duration)
			mustBeLong(duration, height(this.prTrialTable));
			if this.prResolution > 0
				duration = round(duration ./ this.prResolution) * this.prResolution;
			end
			this.prTrialTable.duration = duration;
		end
		
		function this = set.parameterValue (this, parameterValue)
			mustBeSized(parameterValue, 1, height(this.prTrialTable));
			mustBeSized(parameterValue, 2, sum(this.prParameter));
			isParameter = find(this.prParameter);
			for i=1:size(parameterValue,2)
				this.prTrialTable{:,isParameter(i)} = parameterValue(:,i);
			end
		end
		
		function this = set.trialTable (this, trialTable)
			if ~isempty(trialTable) && ~istable(trialTable)
				[this.name, trialTable] = readTrialTable(trialTable);
			end
			if isempty(trialTable)
				this.prTrialTable(:,:) = [];
				this.prLabel = logical.empty;
				this.prParameter = logical.empty;
				return;
			end
			columnName	= trialTable.Properties.VariableNames;
			isNumeric	= varfun(@isnumeric, trialTable, 'OutputFormat', 'uniform');
			isString	= varfun(@isstring, trialTable, 'OutputFormat', 'uniform');
			[ex,idx]	= ismember(this.prTrialTypeColumn, columnName);
			if ~all(ex) || ~all(isNumeric(idx(ex)) | isString(idx(ex)))
				error('trial:trialType', 'This trial table does not contain the "trial_type" column or its equivalent.');
			end
			
			ex = columnName == "onset";
			if any(ex)
				if ~isNumeric(ex)
					error('trial:onset', 'The "onset" column should contain numeric values.');
				end
				isNumeric(ex) = false;
			else
				trialTable.onset(:) = 0;
				isNumeric(end+1) = false;
			end
			
			ex = columnName == "duration";
			if any(ex)
				if ~isNumeric(ex)
					error('trial:duration', 'The "duration" column should contain numeric values.');
				end
				isNumeric(ex) = false;
			else
				trialTable.duration(:) = 0;
				isNumeric(end+1) = false;
			end
			
			this.prTrialTable = trialTable;
			this.prLabel = isString;
			this.prParameter = isNumeric;
		end
		
		function this = set.trialTypeColumn (this, trialTypeColumn)
			assert(length(unique(trialTypeColumn)) == length(trialTypeColumn), 'Trial type names must be unique.');
			mustBeMember(trialTypeColumn, this.prTrialTable.Properties.VariableNames(this.prLabel));
			this.prTrialTypeColumn = trialTypeColumn;
		end
		
		function this = set.resolution (this, resolution)
			this.prResolution = resolution;
			if resolution > 0
				this.prTrialTable.onset = round(this.prTrialTable.onset ./ this.prResolution) * this.prResolution;
				this.prTrialTable.duration = round(this.prTrialTable.duration ./ this.prResolution) * this.prResolution;
			end
		end
		
		function Pcb1 = get.cb1Matrix (this)
			%  Computes the first-order counter-balance
			%  matrix. The number in element i,j is the number of times that
			%  condition i is followed by condition j.
			[c, trial_id] = getConditions(this);
			n = length(c);
			Ncb1 = accumarray([trial_id(1:end-1), trial_id(2:end)], 1, [n,n]);
			
			%  Computes an estimate of the first-order
			%  counter-balance PROBABILITY matrix. The value in element i,j is the
			%  probability (or rate) that condition i was followed by condition
			%  j. This does not include condition 0. In theory, the rows of
			%  Pcb1 should sum to 1.0, but this will not be the case for
			%  which ever condition the sequence ends on.
			tpc = accumarray(trial_id, 1, [n,1])';
			Pcb1 = Ncb1 ./ tpc;
		end
		
		function cb1err = get.cb1Error (this)
			Pcb1 = this.cb1Matrix;
			
			% Computes the ideal first-order
			% counter-balance PROBABILITY matrix. The value in element i,j is the
			% ideal probability that condition i should be followed by condition
			% j, which is just equal to the probability of condition j. This does
			% not include condition 0.
			[c, trial_id] = getConditions(this);
			n = length(c);
			tpc = accumarray(trial_id, 1, [n,1])';
			IdealPcb1 = repmat(tpc / this.totTrials, n, 1);
			
			% Computes a measure of how far a given sequence is
			% from having ideal first-order counter-balancing. It is computed as
			% the relative difference between the ideal counter-balance
			% probability matrix and the actual matrix, averaged over all the
			% elements in the matrix.
			cb1err = abs(Pcb1 - IdealPcb1) ./ IdealPcb1;
			cb1err = mean(cb1err(:));
		end
	end
	
	methods (Access = public, Static)
		function this = random (numTrials, params)
			%random     Random search of (counter-balanced) sequences
			%
			%  This function create trial lists with pseudo-random sequences
			%  of treatments, optionally optimized for first order counter-balancing.
			%
			%  SEQ = ni.glm.fmri.TrialList.random(N), where N is a vector
			%  of K items, K being the number of treatments, produces a pseudo-random
			%  sequence where the ith treatment is presented N(i) times.
			%  The total length of the sequence is equal to sum(N).
			%
			%  SEQ = ni.glm.fmri.TrialList.random(N, 'Condition', NAME) allows to specify
			%  the names of the K conditions.
			%
			%  SEQ = ni.glm.fmri.TrialList.random(N, 'MaxTime', MINUTES) searches for the
			%  given amount of time and selects the best sequence in terms of
			%  first-order counter-balancing of trials.
			%
			%  SEQ = ni.glm.fmri.TrialList.random(N, 'MaxIterations', N) searches for the
			%  given amount of iterations and selects the best sequence in terms of
			%  first-order counter-balancing of trials.
			%
			%  SEQ = ni.glm.fmri.TrialList.random(N, 'NumLists', S) returns the best S sequences.
			
			arguments
				numTrials(1,:)				double {mustBeInteger, mustBePositive}
				params.Condition(1,:)		string {mustBeNonzeroLengthText}
				params.MaxTime(1,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
				params.MaxIterations(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
				params.NumLists(1,1)		double {mustBeReal, mustBeFinite, mustBePositive} = 1
			end
			
			this = ni.glm.fmri.TrialList(numTrials);
			if isfield(params, 'Condition')
				j = double(extractAfter(this.condition, "Condition "));
				this.condition = params.Condition(j);
				params = rmfield(params, 'Condition');
			end
			params = namedargs2cell(params);
			this = randomizeSequence(this, params{:});
		end
		
		function this = balanced (n, params)
			%balanced     Random search of type 1 sequences with index 1
			%
			%  T = ni.glm.fmri.TrialList.balanced(N), where N is the number of
			%  conditions (6 <= N <= 34), returns a list of N^2 trials made of N
			%  permutations of the conditions, where the order of the conditions
			%  is counter-balanced. N can also be a vector of 6 to 34 condition
			%  names.
			%
			%  T = ni.glm.fmri.TrialList.balanced(N, MaxTime=MINUTES) searches
			%  for the given time and returns the best sequence found.
			%
			%  T = ni.glm.fmri.TrialList.balanced(N, MaxIterations=K) generates
			%  K sequences and returns the best one.
			%
			%  T = ni.glm.fmri.TrialList.balanced(..., NumLists=S) returns the
			%  best S trial lists.
			%
			%  See also ni.stats.type1seq for the algorithm and its reference.
			
			arguments
				n
				params.MaxTime(1,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
				params.MaxIterations(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
				params.NumLists(1,1)		double {mustBeInteger, mustBePositive} = 1
			end
			
			if isnumeric(n)
				mustBeType1ValidLength(n);
				c = "Condition " + (1:n);
			else
				c = mustBeString(n);
				n = length(c);
				mustBeType1ValidLength(n);
			end
			
			params = namedargs2cell(params);
			seq = ni.stats.type1seq(n, params{:});
			this = repmat(ni.glm.fmri.TrialList(repmat(n,1,n)), 1, size(seq,1));
			for i=1:length(this)
				this(i).trialType = c(seq(i,:));
			end
		end
	end
	
	methods (Access = public)
		function P = paradigm (this, varargin)
			P = paradigm(ni.glm.fmri.Protocol(this), varargin{:});
		end
		
		function sequence = randomizeSequence (this, params)
			%randomizeSequence     Random search of (counter-balanced) sequences
			%
			%  This function randomizes the sequence of trials, optionally
			%  optimizing for first order counter-balancing.
			%
			%  T = randomizeSequence(T), where T is a TrialList object, produces
			%  a pseudo-random sequence with the same number of trials for each
			%  condition in T.
			%
			%  T = randomizeSequence(T, 'MaxTime', MINUTES) searches for the
			%  given amount of time and selects the best sequence in terms of
			%  first-order counter-balancing of trials.
			%
			%  T = randomizeSequence(T, 'MaxIterations', N) searches for the
			%  given amount of iterations and selects the best sequence in terms of
			%  first-order counter-balancing of trials.
			%
			%  T = randomizeSequence(T, 'NumLists', S) returns the best S sequences.
			
			arguments
				this(1,1)					ni.glm.fmri.TrialList
				params.MaxTime(1,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
				params.MaxIterations(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
				params.NumLists(1,1)		double {mustBeReal, mustBeFinite, mustBePositive} = 1
			end
			
			n			= this.totTrials;
			sequence	= ni.glm.fmri.TrialList.empty;
			cberr		= [];
			startime	= datetime;
			generated	= 0;
			params.MaxTime = minutes(params.MaxTime);
			
			while true
				%  Generate random sequence
				that = this;
				that.trialType = that.trialType(randperm(n));
				
				% add it to the list of found arrays
				sequence(end+1) = that; %#ok<AGROW>
				cberr(end+1) = that.cb1Error; %#ok<AGROW>
				
				% filter by criterion
				if length(sequence) > params.NumLists
					[~,idx] = sort(cberr, 'ascend');
					idx = idx(1:params.NumLists);
					sequence = sequence(idx);
					cberr = cberr(idx);
				end
				
				% check termination rule
				generated = generated + 1;
				if length(sequence) == params.NumLists
					if params.MaxIterations > 0
						if generated >= params.MaxIterations
							break;
						end
					elseif params.MaxTime > 0
						if datetime - startime >= params.MaxTime
							break;
						end
					else
						break;
					end
				end
			end
			
			if ~isscalar(sequence)
				for i=1:length(sequence)
					sequence(i).name = sequence(i).name + " (sequence " + i + ")";
				end
			end
		end
		
		function schedules = randomizeOnsets (this, params)
			%randomizeOnsets    Generate trial schedules for an fMRI sessions
			%
			%  The function performs a random search into the space of
			%  possible timings (onsets and durations of each trial) while
			%  respecting the given set of contraints, and returns the best
			%  list(s).
			%
			%  TRIAL = randomizeOnsets(T, 'Param', VALUE, 'Param', VALUE, ...)
			%  generates one or more trial lists starting from trial list T and given
			%  a set of constraints. T is a scalar TrialList object.
			%
			%  Constraints on the sequence can be set using named parameters:
			%
			%  Name             Default       Description
			%  ===============  ============  ===============================
			%  ItiDistribution  "exponential" The distribution of inter-trial
			%                                 intervals ("fixed", "uniform",
			%                                 "exponential", or "nulltrials")
			%
			%  The inter-trial interval (ITI) is defined as the time between the
			%  end of a trial and the beginning of the next one. A "fixed" ITI
			%  distribution simply applies a constant ITI (defined by the MeanITI
			%  parameter) to all trials. A "uniform" ITI distribution applies
			%  random ITIs between MinimumITI and MaximumITI to each trial. An
			%  "exponential" ITI distribution creates random ITIs along a truncated
			%  exponential distribution between MinimumITI and MaximumITI with a
			%  mean ITI of MeanITI. A "nulltrials" ITI distribution generates a
			%  distribution that is similar to a truncated exponential distribution,
			%  by starting with a constant ITI of MinimumITI between trials, and
			%  then randomly adding a certain number of "null" trials into the
			%  sequence, each with an ITI of MinimumITI. Randomization is
			%  constrained so that the number of consecutive null trials does not
			%  exceed MaximumITI. Note that null trials are not returned in the
			%  final sequence.
			%
			%  Algorithms: The algorithm for the "nulltrials" distribution follows
			%  the OPTSEQ program in the FreeSurfer distribution. The algorithm for
			%  the other distributions follow Neurodesign
			%  (https://github.com/neuropower/neurodesign/blob/master/source/src/generate.py).
			%
			%
			%  Parameters affecting the ITI distribution:
			%
			%  Name            Default  Description
			%  ==============  =======  ===============================
			%  MinimumITI      2        Minimum and maximum ITI (required for
			%  MaximumITI      10       "uniform", "exponential", and "nulltrials"
			%                           distributions)
			%
			%  MeanITI         4        Mean ITI (required for "fixed" and
			%                           "exponential" distributions)
			%
			%  TimeResolution  0.1      Determines how finely spaced event onsets
			%                           can be scheduled, i.e., the onsets will
			%                           will only appear at integer multiples
			%                           of this value
			%
			%  TrialDuration   []       Duration in seconds of each trial, given
			%                           as a scalar or as an array with one
			%                           element per condition. If empty, duration
			%                           are left untouched from the input sequence
			%
			%  NullTrials               Number of null trials to be added to the
			%                           schedule (for the "nulltrials" distribution):
			%                           default is the average number of trials
			%                           per condition
			%
			%
			%  Parameters affecting output values and optimization:
			%
			%  Name            Default  Description
			%  ==============  =======  ===============================
			%  NumLists        1        Number of schedules to be generated
			%
			%  MaxTime         0        If zero, generate NumLists random
			%                           lists and exit; if greater than zero,
			%                           go on generating random lists for
			%                           MaxTime minutes and then select the best
			%                           NumLists lists
			%
			%  MaxIterations   0        If zero, generate NumLists random
			%                           lists and exit; if greater than zero,
			%                           generate MaxIterations random lists and
			%                           then select the best NumLists lists
			%
			%  If MaxTime or MaxItarations are greater than zero, in order to select
			%  the best lists, an fMRI design matrix is created and the efficiency of a
			%  set of contrasts is computed. The following parameters determine how
			%  to create the design matrix and the contrasts:
			%
			%  Name                Default  Description
			%  ================    =======  ===============================
			%  TR                  2        Repetition time in seconds
			%
			%  FirPoints           0        Number of finite impulse response
			%                               predictors used to model the HRF
			%                               (one each TR): set to 0 to use a
			%                               canonical HRF instead
			%
			%  MainEffects         true     Set to true to include main effects
			%                               (i.e., conditions vs. the baseline) in
			%                               the efficiency computation
			%
			%  DifferentialEffects true     Set to true to include differential
			%                               effects (i.e., differences between
			%                               conditions) in
			%                               the efficiency computation
			%
			%  Contrast            struct   Custom contrast to include in
			%                               the efficiency computation
			
			arguments
				this(1,:)							ni.glm.fmri.TrialList
				params.ItiDistribution(1,1)			string {mustBeMember(params.ItiDistribution,["fixed","uniform","exponential","nulltrials"])} = "exponential"
				params.MinimumITI(1,1)				double {mustBeReal, mustBeFinite, mustBePositive} = 2
				params.MaximumITI(1,1)				double {mustBeReal, mustBeFinite, mustBePositive} = 10
				params.MeanITI(1,1)					double {mustBeReal, mustBeFinite, mustBePositive} = 4
				params.TimeResolution(1,1)			double {mustBeReal, mustBeFinite, mustBeNonnegative} = 328946
				params.TrialDuration(1,:)			double {mustBeReal, mustBeFinite, mustBeNonnegative} = []
				params.NullTrials(1,1)				double {mustBeInteger, mustBePositive} = 328946
				params.NumLists(1,1)				double {mustBeReal, mustBeFinite, mustBePositive} = 1
				params.MaxTime(1,1)					double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
				params.MaxIterations(1,1)			double {mustBeInteger, mustBeNonnegative} = 0
				params.TR(1,1)						double {mustBeReal, mustBeFinite, mustBePositive} = 2
				params.FirPoints(1,1)				double {mustBeInteger, mustBeNonnegative} = 0
				params.MainEffects(1,1)				logical = true
				params.DifferentialEffects(1,1)		logical = true
				params.Contrast(1,1)				struct = struct
			end
			
			if params.MaxIterations > 0 && params.MaxTime > 0
				error('Specify either MaxTime or MaxIterations, not both.');
			end
			params.MaxTime = minutes(params.MaxTime);
			
			% Check parameters
			if ~isempty(params.TrialDuration)
				for s=1:length(this)
					trialDuration = mustBeColumnVector(params.TrialDuration, this(s).numConditions);
					[~,j] = ismember(this(s).trialType, this(s).condition);
					this(s).duration = trialDuration(j);
				end
			end
			if params.NullTrials == 328946
				params.NullTrials = round(mean(cat(2,this.trialsPerCondition)));
			end
			if params.TimeResolution ~= 328946
				[this.resolution] = deal(params.TimeResolution);
			end
			
			% Prepare computation
			switch params.ItiDistribution
				case "fixed"
				case "uniform"
					mustBeGreaterThan(params.MaximumITI, params.MinimumITI);
				case "exponential"
					mustBeGreaterThan(params.MaximumITI, params.MinimumITI);
					mustBeGreaterThan(params.MeanITI, params.MinimumITI);
					mustBeLessThan(params.MeanITI, params.MaximumITI);
					params = computeLambda(params);
				case "nulltrials"
					mustBeGreaterThan(params.MaximumITI, params.MinimumITI);
					params.MaxNullSequence = (params.MaximumITI - params.MinimumITI) / params.MinimumITI;
			end
			
			schedules = repmat({ni.glm.fmri.TrialList.empty}, size(this));
			for s=1:length(this)
				sched = this(s);
				startime = datetime;
				generated = 0;
				effic = [];
				eff = 0;
				while true
					% Generate random ITIs
					switch params.ItiDistribution
						case "fixed"
							iti = params.MeanITI;
						case "uniform"
							iti = rand(sched.totTrials, 1) .* (params.MaximumITI - params.MinimumITI) + params.MinimumITI;
						case "exponential"
							iti = randTruncExpon(params, sched.totTrials);
							%iti = fixIti(iti, params.MeanITI, params.MinimumITI, params.MaximumITI, sched.resolution);
						case "nulltrials"
							iti = nulltrialsITI(sched, params);
					end
					ons = [0; cumsum(sched.duration + iti)];
					ons = ons(1:end-1);
					if sched.resolution > 0
						ons = round(ons / sched.resolution) * sched.resolution;
					end
					sched.onset = ons;
					
					% Compute efficiency
					if params.MaxIterations > 0 || params.MaxTime > 0
						eff = efficiency(sched, ...
							'TR',					params.TR, ...
							'FirPoints',			params.FirPoints, ...
							'MainEffects',			params.MainEffects, ...
							'DifferentialEffects',	params.DifferentialEffects, ...
							'Contrast',				params.Contrast);
					end
					
					% Filter by criterion
					schedules{s}(end+1,1) = sched;
					effic(end+1) = eff; %#ok<AGROW>
					if length(schedules{s}) > params.NumLists
						[~,idx] = sort(effic, 'descend');
						idx = idx(1:params.NumLists);
						schedules{s} = schedules{s}(idx);
						effic = effic(idx);
					end
					
					% check termination rule
					generated = generated + 1;
					if length(schedules{s}) == params.NumLists
						if params.MaxIterations > 0
							if generated >= params.MaxIterations
								break;
							end
						elseif params.MaxTime > 0
							if datetime - startime >= params.MaxTime
								break;
							end
						else
							break;
						end
					end
				end
			end
			schedules = cat(2, schedules{:});
		end
		
		function eff = efficiency (this, params)
			%efficiency    Estimate efficiency of a trial list
			%
			%  EFF = efficiency(T, 'ParamName', PARAMVALUE, ...) estimates
			%  the efficiency of a trial list. Accepted parameters are:
			%
			%  Name                Default  Description
			%  =========           =======  ===============================
			%  TR                  2        Repetition time in seconds
			%
			%  FirPoints           0        Number of finite impulse response
			%                               predictors used to model the HRF
			%                               (one each TR): set to 0 to use a
			%                               canonical HRF instead
			%
		    %  MainEffects         true     Set to true to include main effects
			%                               (i.e., conditions vs. the baseline) in
			%                               the efficiency computation
			%
			%  DifferentialEffects true     Set to true to include differential
			%                               effects (i.e., differences between
			%                               conditions) in
			%                               the efficiency computation
			%
			%  Contrast            struct   Custom contrast to include in
			%                               the efficiency computation
			
			arguments
				this(1,:)						ni.glm.fmri.TrialList
				params.TR(1,1)					double {mustBeReal, mustBeFinite, mustBePositive} = 2
				params.FirPoints(1,1)			double {mustBeInteger, mustBeNonnegative} = 0
				params.MainEffects(1,1)			logical = true
				params.DifferentialEffects(1,1)	logical = true
				params.Contrast(1,1)			struct = struct
			end

			eff = NaN(size(this));
			st = warning('off', 'MATLAB:nearlySingularMatrix');
			for i=1:length(this)
				X = computeDesignMatrix(this(i), params.TR, params.FirPoints);
				if ~isempty(X)
					C = zeros(1, size(X,2));
					if params.MainEffects
						C = [C; mainContrast(this(i), params.FirPoints)]; %#ok<AGROW> 
					end
					if params.DifferentialEffects
						C = [C; diffContrast(this(i), params.FirPoints)]; %#ok<AGROW> 
					end
					fn = fieldnames(params.Contrast);
					[ex,idx] = ismember(fn, this(i).condition);
					if ~all(ex)
						error('Contrast specifies conditions that do not exist.');
					end
					C2 = [];
					for j=1:length(ex)
						C2(:,idx(j)) = (params.Contrast.(fn{j}))'; %#ok<AGROW>
					end
					C = [C; C2]; %#ok<AGROW>
					
					%e(C,X) = trace( C'*inv(X'X)*C )^-1
					eff(i) = 1 / trace(C / (X'*X) * C');
				end
			end
			warning(st);
		end
		
		function save (this, fileName)
			if isempty(this.prTrialTable)
				return;
			end
			[~,~,e] = fileparts(fileName);
			switch e
				case '.tsv'
					options = {'FileType', 'text', 'Delimiter', '\t', 'Encoding', 'UTF-8'};
				case '.csv'
					options = {'Encoding', 'UTF-8'};
				otherwise
					options = {};
			end
			T = cat(1, this.trialTable);
			T.Properties.VariableNames{1} = 'trial_type';
			writetable(T, fileName, options{:});
		end
	end
	
	methods (Access = private)
		function this = setupListWithNumericArg (this, n)
			arguments
				this(1,1)	ni.glm.fmri.TrialList
				n(1,:)		double {mustBeInteger, mustBePositive}
			end
			
			this = setupWithTrialTypes(this, "Condition " + (1:length(n)), n);
			this = randomizeSequence(this);
		end
		
		function this = setupWithTrialTypes (this, trial_type, numTrials)
			arguments
				this(1,1)		ni.glm.fmri.TrialList
				trial_type(:,1)	string {mustBeNonzeroLengthText}
				numTrials(1,:)	double {mustBeInteger, mustBePositive}
			end
			
			trialIndex			= arrayfun(@(id,n)repmat(id,n,1), 1:length(trial_type), numTrials, 'UniformOutput', false);
			trial_type			= trial_type(cat(1, trialIndex{:}));
			onset				= zeros(size(trial_type)); %#ok<PROPLC>
			duration			= onset; %#ok<PROPLC>
			this.prTrialTable	= table(trial_type, onset, duration); %#ok<PROPLC>
		end
		
		function [cond, idx] = getConditions (this)
			[cond, ~, idx] = unique(this.trialType', 'stable');
		end
		
		function X = computeDesignMatrix (this, tr, firPoints)
			[ons,idx] = max(this.onset);
			dur = ons + this.duration(idx);
			k  = ceil(dur / tr);
			if k == 0
				X = [];
				return;
			end
			
			T  = 16;
			T0 = 9;
			dt = tr / T;
			
			c = this.condition;
			X = cell(size(c));
			for i=1:length(c)
				row = this.trialType == c(i);
				if isempty(row)
					continue;
				end
				
				ons = this.onset(row);
				dur = this.duration(row);
				
				%-Peri-stimulus times {seconds}
				pst   = (0:(k-1))*T*dt - min(ons);
				for j = 1:length(ons)
					w      = (0:(k-1))*T*dt - ons(j);
					v      = find(w >= 0);
					pst(v) = w(v);
				end
				
				%-Interaction with causes (u) - 1st = main effects
				u = ons.^0;
				
				%-And scale so sum(u*dt) = number of events, if event-related
				if ~any(dur)
					u = u/dt;
				end
				
				%-Create stimulus functions (32 bin offset)
				ton       = round(ons/dt) + 33;               % onsets
				tof       = round(dur/dt) + ton + 1;          % offset
				sf        = zeros(k*T + 128, 1);
				ton       = max(ton,1);
				tof       = max(tof,1);
				for j = 1:length(ton)
					if size(sf,1) > ton(j)
						sf(ton(j)) = sf(ton(j)) + u(j);
					end
					if size(sf,1) > tof(j)
						sf(tof(j)) = sf(tof(j)) - u(j);
					end
				end
				sf        = cumsum(sf);                       % integrate
				sf        = sf(1:(k*T + 32));                 % stimulus
				
				%-Convolve stimulus functions with basis functions
				if firPoints == 0
					bf = spm_hrf(dt, [], T);
				else
					bf = kron(eye(firPoints), ones(T,1));
				end
				numBf = size(bf,2);
				X{i} = zeros(length(sf), numBf);
				for p = 1:numBf
					x = conv(sf,bf(:,p));
					X{i}(:,p) = x(1:length(sf));
				end
				
				%-Resample regressors at acquisition times (32 bin offset)
				X{i} = X{i}((0:(k - 1))*T + T0 + 32,:);
				
				%-Orthogonalise (within trial type)
				X{i} = spm_orth(X{i});
			end
			
			%-Confounds: Session effects
			X = cat(2, X{:});
			X(:,end+1) = 1;
		end

		function C = mainContrast (this, firPoints)
			C = eye(this.numConditions);
			if firPoints > 0
				C = kron(C, eye(firPoints));
			end
			C(:,end+1) = 0;
		end

		function C = diffContrast (this, firPoints)
			C = orth(diff(eye(this.numConditions))')';
			if firPoints > 0
				C = kron(C, eye(firPoints));
			end
			C(:,end+1) = 0;
		end
	end
end

function [name, tableData] = readTrialTable (filename)
	arguments
		filename(1,1)	string {mustBeFile}
	end
	
	[~,name,e] = fileparts(filename);
	switch e
		case '.tsv'
			options = {'FileType', 'text', 'Delimiter', '\t', 'Encoding', 'UTF-8', 'TreatAsMissing', 'n/a'};
		case '.csv'
			options = {'Encoding', 'UTF-8'};
		otherwise
			options = {};
	end
	try
		tableData = readtable(filename, ...
			'TextType',				'string', ...
			'DatetimeType',			'datetime', ...
			'ReadVariableNames',	true, ...
			'ReadRowNames',			false, ...
			options{:});
	catch
		tableData = [];
	end
end

function iti = nulltrialsITI (schedule, params)
	% Create a non-random sequence of 0s and 1s, 1 = Non-Null
	sequence = [ones(schedule.totTrials, 1); zeros(params.NullTrials, 1)];
	
	% Randomize the sequence of nulls and non-nulls
	sequence = randomPermutationWithLimit(sequence, params.MaxNullSequence, params.MaximumITI);
	sequence(sequence == 1) = schedule.trialSequence;
	
	% Compute the the timing
	iti   = (0:(length(sequence)-1)) .* params.MinimumITI;
	onset = [0; cumsum(iti)];
	onset(end) = [];
	onset = onset(sequence > 0);
	iti   = [diff(onset); 0];
end

function params = computeLambda (params)
	params.Lambda = fminbnd(@difexp, 10e-9, 100);
	check = randTruncExpon(params, 100000);
	if abs(mean(check) - params.MeanITI) > 0.1
		error("Error when figuring out lambda for exponential distribution: can't compute lambda.");
	end
	
	function d = difexp (lambda)
		dst = truncExponDist((params.MaximumITI - params.MinimumITI)/lambda);
		d = abs(mean(dst) .* lambda + params.MinimumITI - params.MeanITI);
	end
end

function iti = fixIti (iti, meanIti, minIti, maxIti, resolution) %#ok<DEFNU>
	totalDiff = sum(iti) - meanIti * length(iti);
	while abs(totalDiff) > resolution && mean(iti) > meanIti
		chid = randi(length(iti),1);
		if iti(chid)-minIti <= resolution || maxIti-iti(chid) <= resolution
			continue;
		end
		iti(chid) = iti(chid) - sign(totalDiff) * resolution;
		totalDiff = sum(iti) - meanIti * length(iti);
	end
end

function D = truncExponDist (maxv)
	D = truncate(makedist('Exponential'), -Inf, maxv);
end

function smp = randTruncExpon (params, n)
	dst = truncExponDist((params.MaximumITI - params.MinimumITI) / params.Lambda);
	smp = random(dst,n, 1) .* params.Lambda + params.MinimumITI;
end

function v = randomPermutationWithLimit (v, lim, tNullMax)
	% randomPermutationWithLimit
	% randomly permute members of a list but limit
	% the maximum number of times member 0 can appear back-to-back. For
	% example, if lim=5, then v[n]...v[n+5] could not be all be 0. This is
	% done by randomly permuting the sequence until a legal one is found.
	% Returns  0 upon successfully finding a legal sequence. Returns -1
	% if the maximum number of iterations is exceeded.
	
	nitersmax = 1000000;
	n = length(v);
	for niters=1:nitersmax
		% Permute the list
		v = v(randperm(n));
		
		% Assure that first event is non-null. Swap with first non-null
		if ~v(1)
			v(find(v, 1, 'first')) = 0;
			v(1) = 1;
		end
		
		% Count the max run length of items whose val is 0
		if all(diff([0; find(v); n+1]) <= lim+1)
			return;
		end
	end
	
	error("Could not enforce MaximumITI=%f (ntries=%f).\n" + ...
		"You will need to reduce the number of time points\n" + ...
		"or increase the number of presentations.\n", tNullMax, nitersmax);
end

function a = mustBeColumnVector (a,dim)
	if ~isvector(a)
		error('Value must be a vector.');
	end
	a = a(:);
	if nargin > 1
		if isscalar(a)
			a = repmat(a,dim,1);
		elseif length(a) ~= dim
			error('Invalid argument dimensions.')
		end
	end
end

function mustBeLong(a,dim)
	if length(a) ~= dim
		error('Invalid argument dimensions.')
	end
end

function mustBeSized(a,dim,siz)
	if size(a,dim) ~= siz
		error('Invalid argument dimensions.')
	end
end

function mustBeType1ValidLength (val)
	arguments
		val(1,1) double {mustBeInteger, mustBePositive, mustBeGreaterThanOrEqual(val,6), mustBeLessThanOrEqual(val, 34)} %#ok<INUSA>
	end
end

function val = mustBeString (val)
	arguments
		val(:,1)	string {mustBeNonzeroLengthText}
	end
end

