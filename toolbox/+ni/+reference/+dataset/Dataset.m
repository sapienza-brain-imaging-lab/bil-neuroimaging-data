classdef (Abstract) Dataset < ni.types.Dataset & mixin.serializable & mixin.comparable
	properties (GetAccess = public, SetAccess = {?ni.reference.dataset.Dataset, ?io.serializer})
		name(1,1)			string = string(missing)
		scanType(1,1)		ni.types.ScanType = ni.types.ScanType.Unknown
		file(1,:)			ni.reference.File
	end

	properties (Access = ?io.serializer)
		prHasVolumes		= true
		prHasSurfaces		= false
		prHasParcels		= false
	end

	properties (GetAccess = public, SetAccess = private, Transient, NonCopyable)
		loaded				= false
	end

	properties (Access = private, Transient, NonCopyable)
		contents			ni.dataset.Dataset
		dataListener		= []
	end

	methods (Static)
		function this = loadobj (this)
			if isempty(this.renderOptions)
				if this.type == ni.types.DatasetType.Label
					this.renderOptions = ni.render.options.LabelRenderOptions;
				else
					this.renderOptions = ni.render.options.MapRenderOptions;
				end
			end
		end
	end

	methods
		function this = Dataset (type, data, name, arg)
			arguments
				type(1,1)				ni.types.DatasetType
				data					{mustBeA(data, ["char","cell","string","ni.dataset.Dataset","ni.image.ImageFile","ni.reference.File"])} = string.empty
				name(1,1)				string = string(missing)
				arg.scanType(1,1)		ni.types.ScanType = ni.types.ScanType.Unknown
				arg.hasVolumes(1,1)		logical = true
				arg.hasSurfaces(1,1)	logical = false
				arg.hasParcels(1,1)		logical = false
			end

			this = this@ni.types.Dataset(type);

			if isa(data, 'ni.dataset.Dataset')
				if isempty(data)
					this(:) = [];
				else
					assert(this.type == data(1).type, 'Wrong dataset type.');
					this.contents		= data(1);
					this.loaded			= true;
					this.name			= name;
					this.scanType		= arg.scanType;
					this.prHasVolumes	= hasVolumes(data(1));
					this.prHasSurfaces	= hasSurfaces(data(1));
					this.prHasParcels	= hasParcels(data(1));
					this.surfaceSet		= data(1).surfaceSet;
					this.renderOptions	= data(1).renderOptions;
					data(1) = onLoad(this, data(1));
					initialize(this, data(1).source);
					if ismissing(this.name)
						if isprop(data(1), 'name')
							this.name = data(1).name;
						elseif isprop(data(1), 'rows') && isprop(data(1).rows, 'map')
							this.name = data(1).rows.map(1).name;
						end
						if ismissing(this.name)
							this.name = string(this.type);
						end
					end
					if ~isscalar(data)
						arg = namedargs2cell(arg);
						for i=2:numel(data)
							this(i) = feval(class(this), data(i), name, arg{:});
						end
					end
				end
				return;
			end

			this.name = name;
			this.scanType = arg.scanType;
			this.prHasVolumes = arg.hasVolumes;
			this.prHasSurfaces = arg.hasSurfaces;
			this.prHasParcels = arg.hasParcels;
			initialize(this, data);
		end
	end

	methods (Access = private)
		function initialize (this, data)
			this.file = ni.reference.File(data);
			if ~isempty(this.file)
				if ismissing(this.name)
					[~, this.name] = fileparts(this.file(1).fileName);
				end
				if ~this.loaded && all([this.file.loaded])
					onGetDataset(this);
				end
			end
		end
	end

	methods (Access = public, Sealed)
		function setReferencePath (this, referencePath)
			arguments
				this(1,:)			ni.reference.dataset.Dataset
				referencePath(1,1)	string
			end

			for i=1:length(this)
				this(i).file = setReferencePath(this(i).file, referencePath);
				setReferencePath(this(i).surfaceSet.surface, referencePath);
			end
		end

		function [varargout] = save (this)
			arguments
				this(1,1)	ni.reference.dataset.Dataset
			end

			fileName = string(missing);
			if hasVolumes(this) && hasSurfaces(this)
				switch this.type
					case ni.types.DatasetType.Map
						ext = ".dscalar.nii";
					case ni.types.DatasetType.Label
						ext = ".dlabel.nii";
					case ni.types.DatasetType.TimeSeries
						ext = ".dseries.nii";
				end
				types = "nifti";
			elseif hasVolumes(this)
				ext = ".nii";
				types = ["nifti1","nifti"];
			elseif hasSurfaces(this)
				switch this.type
					case ni.types.DatasetType.Map
						ext = ".func.gii";
					case ni.types.DatasetType.Label
						ext = ".label.gii";
					case ni.types.DatasetType.TimeSeries
						ext = ".time.nii";
				end
				types = ["nifti","gifti","giftiext"];
			else
				if nargout
					varargout{1} = fileName;
				end
				return;
			end

			if ismissing(this.name)
				fileName = "unnamed" + ext;
			else
				fileName = this.name + ext;
			end

			filters = strings(0,2);
			if any(types == "nifti")
				filters(end+1,:) = ["*.nii", "NIFTI2 image"];
			end
			if any(types == "nifti1")
				filters(end+1,:) = ["*.hdr", "NIFTI1 image"];
			end
			if any(types == "gifti")
				filters(end+1,:) = ["*.gii", "GIFTI surface file"];
			end

			[fileName, pname] = uiputfile(filters, '', fileName);
			if isequal(fileName, 0)
				fileName = string(missing);
			else
				fileName = fullfile(pname, fileName);
				dataset = getDataset(this);
				save(dataset, fileName);
			end
			if nargout
				varargout{1} = fileName;
			end
		end

		function disp (this)
			if numel(this) > 1
				Name = [this.name]';
				Type = [this.type]';
				HasVolumes = [this.prHasVolumes]';
				HasSurfaces = [this.prHasSurfaces]';
				HasParcels = [this.prHasParcels]';
				disp(table(Name, Type, HasVolumes, HasSurfaces, HasParcels));
			else
				builtin('disp', this);
			end
		end
	end

	methods (Access = protected, Sealed)
		function e = compareObjects (this, that)
			e = compareObjects@mixin.comparable(this, that);
		end

		function p = getComparableProperties (this)
			p = getComparableProperties@mixin.comparable(this);
		end

		function [b,c] = uniqueObjects (this, varargin)
			[b,c] = uniqueObjects@mixin.comparable(this, varargin{:});
		end
	end

	methods (Access = protected)
		function this = onSetRenderOptions (this, options)
			this = onSetRenderOptions@ni.types.Dataset(this, options);
			if ~isempty(this.contents)
				this.contents.renderOptions = options;
			end
		end

		function dataset = onGetDataset (this)
			if ~this.loaded
				image = load(this.file);
				if isempty(image)
					error('No dataset found in this file.');
				else
					this.contents = image.dataset();
					if isempty(this.contents)
						error('No dataset found in this file.');
					end
					this.contents = onLoad(this, this.contents);
					assert(all([this.contents.type] == this.type), 'Wrong dataset type: should be %s, but is %s.', this.type, this.contents.type);
					if length(this.contents) > 1
						this.contents = combineStructures(this.contents);
					end
					this.contents.surfaceSet = this.surfaceSet;
					this.contents.renderOptions = this.renderOptions;
					this.loaded = true;
					this.prHasVolumes = hasVolumes(this.contents);
					this.prHasSurfaces = hasSurfaces(this.contents);
					this.prHasParcels = hasParcels(this.contents);
					this.dataListener = listener(this.contents, 'DataChanged', @(~,~)notify(this, 'DataChanged'));
				end
			end
			dataset = this.contents;
		end

		function onAddSurface (this, S)
			if this.loaded
				addSurface(this.contents, S);
			end
		end

		function onFlush (this)
			if ~isempty(this.file)
				this.contents(:) = [];
				this.loaded = false;
				this.dataListener = [];
			end
		end

		function flag = onHasBrainModel (this)
			flag = this.prHasVolumes || this.prHasSurfaces;
		end

		function flag = onHasVolumes (this)
			flag = this.prHasVolumes;
		end

		function flag = onHasSurfaces (this)
			flag = this.prHasSurfaces;
		end

		function flag = onHasParcels (this)
			flag = this.prHasParcels;
		end
	end

	methods (Access = protected, Abstract)
		dataset = onLoad (this, dataset)
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	classInfo.CapitalizeXmlNodeNames = true;
	classInfo.Property("name").SerializationMode = "attribute";
	classInfo.Property("scanType").SerializationMode = "attribute";
	setupYesNoProp(classInfo.Property("prHasVolumes"), "hasVolumes");
	setupYesNoProp(classInfo.Property("prHasSurfaces"), "hasSurfaces");
	setupYesNoProp(classInfo.Property("prHasParcels"), "hasParcels");
end

function setupYesNoProp (prop, name)
	prop.SerializedName = name;
	prop.SerializationMode = "attribute";
	prop.Encoder = @encodeYesNo;
	prop.Decoder = @decodeYesNo;
	prop.Optional = true;
end

function value = encodeYesNo (~, value, ~)
	if value
		value = "yes";
	else
		value = "no";
	end
end

function value = decodeYesNo (value, ~)
	value = strcmpi(value, "yes");
end