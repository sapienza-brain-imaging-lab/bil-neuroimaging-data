classdef (Abstract) Region < matlab.mixin.Heterogeneous & mixin.serializable & mixin.comparable
	properties (Access = public)
		name(1,1)					string = "region"
		subject(1,1)				string = string(missing)
	end

	methods (Static, Sealed, Access=protected)
		function defaultObject = getDefaultScalarElement
			defaultObject = ni.region.Sphere;
		end
	end

	methods (Access = public, Sealed)
		function value = extract (this, dataset, eoptions, soptions, earg, sarg, carg)
			arguments
				this(1,:)			ni.region.Region
				dataset(1,1)		ni.types.Dataset
				eoptions(1,1)		ni.region.ExtractionOptions = ni.region.ExtractionOptions
				soptions(1,:)		ni.region.SummaryOptions = ni.region.SummaryOptions
				earg.?ni.region.ExtractionOptions
				sarg.summaryFcn(1,1)	string
				sarg.numComponents(1,1)	double {mustBeInteger, mustBePositive}
				carg.collapse(1,1)		logical = false
			end

			earg = namedargs2cell(earg);
			sarg = namedargs2cell(sarg);
			if length(this) > 1 && carg.collapse
				this = ni.region.Or(this);
			end
			value = ni.region.RegionalData(dataset, this, eoptions, soptions, earg{:}, sarg{:});
		end

		function data = apply (this, target, eoptions, earg, arg)
			arguments
				this(1,:)				ni.region.Region
				target					{mustBeA(target, ["ni.types.Dataset","ni.types.dimensions.BrainModel","ni.space.volume.Volume","ni.types.Surface"]), mustBeScalarOrEmpty} = ni.types.dimensions.BrainModel.empty
				eoptions(1,1)			ni.region.ExtractionOptions = ni.region.ExtractionOptions
				earg.?ni.region.ExtractionOptions
				arg.targetMask(1,:)		logical
				arg.returnDataset(1,1)	logical = true
				arg.collapse(1,1)		logical = false
			end

			fn = fieldnames(earg);
			for i=1:length(fn)
				eoptions.(fn{i}) = earg.(fn{i});
			end

			if isempty(target)
				eoptions.applyTargetMask = false;
			elseif isa(target, 'ni.types.Dataset')
				if ~hasBrainModel(target)
					error("You cannot apply region(s) to a dataset with no brain model defined.");
				end
				target = getDataset(target);
				arg.targetMask = target.mask;
				target = target.space;
			else
				if ~isa(target, 'ni.types.dimensions.BrainModel')
					target = brainModel(target);
				end
				if ~isfield(arg, 'targetMask')
					eoptions.applyTargetMask = false;
				end
			end

			if length(this) > 1 && arg.collapse
				this = ni.region.Or(this);
			end
			if arg.returnDataset
				data = ni.dataset.Dataset.empty;
			else
				data = cell(size(this));
			end
			for i=1:length(this)
				if isempty(target)
					space = defaultSpace(this(i));
					if ~isa(space, 'ni.types.dimensions.BrainModel')
						space = brainModel(space);
					end
				else
					space = target;
				end
				[weight, value] = applyRegion(this(i), space);
				value(weight <= eoptions.partialVolumeThreshold) = NaN;
				if eoptions.applyTargetMask
					value(:,~arg.targetMask) = NaN;
				end
				if arg.returnDataset
					data(i) = ni.dataset.Dataset(ni.types.dimensions.Maps(this(i).name), space, value);
				else
					data{i} = value;
				end
			end
			if ~arg.returnDataset
				try %#ok<TRYNC>
					data = cat(1, data{:});
				end
			end
		end

		function data = dataset (this, arg)
			arguments
				this(1,:)			ni.region.Region
				arg.collapse(1,1)	logical = false
			end

			if isempty(this)
				data = ni.dataset.Dataset.empty;
			else
				data = apply(this, 'collapse', arg.collapse, 'partialVolumeThreshold', 0);
			end
		end

		function mask = getMask (this, space, arg)
			arguments
				this(1,:)				ni.region.Region
				space(1,1)				ni.types.dimensions.BrainModel

				arg.partialVolumeThreshold(1,1)	double {mustBeGreaterThanOrEqual(arg.partialVolumeThreshold,0), mustBeLessThanOrEqual(arg.partialVolumeThreshold,1)} = 0.5

				% The number of times the region should be grown in order to be able to
				% include the peak of the region in all hemispheres. The higher
				% this number is, the safer you are that you are actually including the
				% region.
				arg.growIterations(1,1)		double {mustBeInteger, mustBeNonnegative} = 0
			end

			% Resample the regions to the same space as the statistical map
			region = apply(this, space, partialVolumeThreshold=arg.partialVolumeThreshold, applyTargetMask=false);
			mask = cat(1, region.mask);

			% Grow the regions by dilating it a certain number of times
			if arg.growIterations > 0
				for i=1:length(region)
					space = getGeometry(region(i).space);
					for j=1:arg.growIterations
						mask(i,:) = dilate(space, mask(i,:));
					end
				end
			end
		end


		function save (this, fileName)
			arguments
				this(1,:)		ni.region.Region
				fileName(1,1)	string = string(missing)
			end

			if ~isempty(this)
				if strlength(fileName) == 0
					fileName = this(1).name + ".dscalar.nii";
				end
				save(dataset(this, 'collapse', true), fileName); %#ok<DTSET>
			end
		end

		function this = find (this, arg)
			arguments
				this(1,:)			ni.region.Region
				arg.name(1,:)		string
				arg.subject(1,1)	string
			end

			if isempty(this)
				return;
			end
			if isfield(arg, 'name')
				this = this(ismember([this.name], arg.name));
			end
			if isfield(arg, 'subject')
				if ismissing(arg.subject)
					this = this(ismissing([this.subject]));
				else
					that = this(ismember([this.subject], arg.subject));
					if isempty(that)
						this = this(ismissing([this.subject]));
					else
						this = that;
					end
				end
			end
		end

		function T = table (this)
			T = table([this.name]', [this.subject]', 'VariableNames', ["Name", "Subject"]);
		end

		function disp (this)
			if numel(this) < 2
				builtin('disp', this);
			else
				disp(table(this));
			end
		end
	end

	methods (Access = protected, Abstract)
		[weight, value] = applyRegion (this, target)
	end

	methods (Access = protected)
		function space = defaultSpace (~)
			space = ni.space.volume.Volume;
		end

		function obj = toJson (this, folder)
			obj = toJson@mixin.serializable(this, folder);
			obj.type = class(this);
			obj.type = obj.type((find(obj.type == '.', 1, 'last')+1):end);
		end
	end

	methods (Access = public, Static)
		function R = define (def, folder)
			arguments
				def(1,1)	struct
				folder(1,1)	string {mustBeFolder} = pwd
			end

			fn = fieldnames(def);
			if all(ismember({'type','name'}, fn))
				R = defineSingleRegion(def, folder);
			else
				R = ni.region.Map.empty;
				for i=1:length(fn)
					R(i) = defineSingleRegion(def.(fn{i}), folder);
					R(i).name = fn{i};
				end
			end
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end

	methods (Access = protected, Static)
		function this = construct (decoder)
			this = feval("ni.region." + decoder.Properties.type);
			assert(isa(this, 'ni.region.Region'));
		end
	end
end

function customizeEncoding (classInfo)
	classInfo.DictionaryKey = "name";
	classInfo.Property("name").SerializationMode = "attribute";
	addProperty(classInfo, "type", Encoder=@encodeRegionType);
end

function [this, value] = encodeRegionType (this, ~, ~)
	value = extract(string(class(this)), regexpPattern("[^.]+$"));
end

function R = defineSingleRegion (def, folder)
	if isstring(def) && isscalar(def)
		R = ni.region.Map(def);
	else
		try
			R = feval("ni.region." + def.type);
			assert(isa(R, 'ni.region.Region'));
		catch
			error('Invalid region definition');
		end
		R = fromJson(R, def, folder);
	end
end
