classdef Dataset < ni.types.internal.LinkedObject & ni.types.Dataset
	properties (GetAccess = public, SetAccess = private)
		rows			% Row dimension of the prData (time series, map, or label)
		space			% Spatial dimension of the dataset
		dim				% Dimensions of the prData
	end

	properties (GetAccess = public, SetAccess = public, Dependent)
		mask(1,:)			logical		% Dataset mask
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		defaultMask(1,:)	logical		% Dataset mask
	end

	properties (GetAccess = public, SetAccess = public, Dependent)
		data
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		readOnly
	end

	properties (GetAccess = public, SetAccess = {?ni.dataset.Dataset, ?ni.image.ImageFile})
		source				= ni.image.ImageFile.empty
	end

	properties (Access = private)
		prMask
		prData
	end

	properties (Access = private, Transient)
		prRenderData		ni.dataset.Dataset
		prClusterization	ni.dataset.cluster.Clusterization
	end

	methods
		function this = Dataset (rows, space, dat, readOnly)
			arguments
				rows(1,1)		{mustBeA(rows,["ni.types.dimensions.Maps","ni.types.dimensions.Labels","ni.types.dimensions.Series"])}
				space(1,1)		{mustBeA(space, ["ni.types.dimensions.BrainModel","ni.types.dimensions.Parcels"])}
				dat(:,:)		{mustBeNumeric} = []
				readOnly(1,1)	logical = false
			end

			if isMap(rows)
				type = ni.types.DatasetType.Map;
			elseif isLabel(rows)
				type = ni.types.DatasetType.Label;
			else
				type = ni.types.DatasetType.TimeSeries;
			end

			ddim = [rows.dim, space.dim];
			if isempty(dat)
				dat	= data.buffer(ddim, datatype.Double, readOnly);
			else
				assert(isequal(size(dat), ddim), "Invalid data dimensions.");
				if ~isa(dat, 'data')
					dat = data.buffer(dat, readOnly);
				end
			end

			this			= this@ni.types.internal.LinkedObject(dat);
			this			= this@ni.types.Dataset(type);
			this.dim		= [rows.dim, space.dim];
			this.rows		= rows;
			this.space		= space;
			this.prData		= dat;
			listen(this, 'DataChanged', @this.dataChanged);

			if isBrainModel(this.space)
				j = isSurface(this.space.structure);
				if any(j)
					surfaceSet = [this.space.structure(j).surfaceSet];
					add(this.surfaceSet, [surfaceSet.surface]);
					[this.space.structure(j).surfaceSet] = deal(this.surfaceSet);
				end
			elseif isParcel(this.space)
				j = isSurface(this.space.parcel);
				if any(j)
					surfaceSet = [this.space.parcel(j).surfaceSet];
					add(this.surfaceSet, [surfaceSet.surface]);
					[this.space.parcel(j).surfaceSet] = deal(this.surfaceSet);
				end
			end
		end

		function readOnly = get.readOnly (this)
			readOnly = this.prData.readOnly;
		end

		function mask = get.defaultMask (this)
			% Integer files are read as double: look at the type of the source,
			% unless its values are scaled
			source = this.prData;
			scaled = false;
			while isa(source, 'data.view.DataView')
				scaled = scaled || (isa(source, 'data.view.ScaledDataView') && (source.slope ~= 1 || source.intercept ~= 0));
				source = source.dataSource;
			end
			if isinteger(source) && ~scaled
				mask = this.prData(:,:) > 0;
			else
				mask = isfinite(this.prData(:,:));
			end
			mask = all(mask, 1);
		end

		function mask = get.mask (this)
			mask = getMask(this);
		end

		function set.mask (this, mask)
			if this.readOnly
				error('ni:dataset:readonly', 'This dataset is read-only.');
			end
			if ~isempty(mask)
				assert(length(mask) == this.dim(2), "Invalid mask dimensions.");
			end
			setMask(this, mask);
		end

		function data = get.data (this)
			data = this.prData;
		end

		function set.data (this, dat)
			assert(isequal(size(dat), this.dim), 'Matrix dimensions must agree.');
			if isa(dat, 'data')
				this.prData = dat;
				changeParentObject(this, this.prData);
			elseif isnumeric(dat)
				this.prData = data.buffer(dat); %#ok<PROPLC>
				changeParentObject(this, this.prData);
			else
				error('ni:dataset:data:invalid', 'The data property must be set to a numeric matrix or a Data object.');
			end
		end
	end

	methods (Access = public, Sealed)
		function [flag, index] = hasMap (this, mapName)
			arguments
				this(1,:)			ni.dataset.Dataset
				mapName(1,1)		string
			end

			flag	= false(size(this));
			index	= zeros(size(this));
			row		= [this.rows];
			for i=find(isMap(row))
				found	= mapName == [row(i).map.name];
				flag(i) = any(found);
				if flag(i)
					index(i) = find(found,1);
				end
			end
		end

		function flag = hasStructure (this, structure)
			arguments
				this(1,:)			ni.dataset.Dataset
				structure(1,:)		{mustBeA(structure,["char","string","cell","ni.types.BrainStructure"])}
			end

			if ischar(structure) || iscell(structure) || isstring(structure)
				structure = ni.types.BrainStructure(string(structure));
			end

			flag = false(size(this));
			sp   = [this.space];
			for i=find(isBrainModel(sp))
				flag(i) = any(ismember(structure, [sp(i).structure.brainStructure]));
			end
		end

		function mask = parcel (this, parcel)
			arguments
				this(1,1)			ni.dataset.Dataset
				parcel(1,:)			{mustBeA(parcel,["numeric","logical","char","string","cell"])} = []
			end

			try
				mask = filterParcels(this, parcel);
			catch
				mask = false(1, this.dim(2));
			end
		end

		function mask = structure (this, structure)
			arguments
				this(1,1)			ni.dataset.Dataset
				structure(1,:)		{mustBeA(structure,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
			end

			mask = structureMask(this.space, structure);
		end

		function idx = indices (this, structure, arg)
			arguments
				this(1,1)			ni.dataset.Dataset
				structure(1,:)		{mustBeA(structure,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
				arg.Collapse(1,1)	logical = true
			end

			idx = indices(this.space, structure, 'Collapse', arg.Collapse);
		end

		function flag = sameType (this)
			arguments
				this(1,:)	ni.dataset.Dataset
			end

			if isempty(this)
				flag = true;
				return;
			end

			flag = false;

			rowdim = [this.rows];
			if ~isscalar(unique([rowdim.type]))
				return;
			end
			if isTimeSeries(rowdim(1)) && ~isscalar(unique([rowdim.step]))
				return;
			end

			flag = true;
		end

		function flag = sameSpace (this)
			arguments
				this(1,:)	ni.dataset.Dataset
			end

			if isempty(this)
				flag = true;
				return;
			end
			if ~isscalar(unique([this.space]))
				flag = false;
				return;
			end
			flag = sameType(this);
		end

		function this = commonSpace (this)
			arguments
				this(1,:)	ni.dataset.Dataset
			end

			if ~all(hasBrainModel(this))
				error('This operation requires dataset with a BrainModel dimension.');
			end
			this = applyMask(this);
			if numel(this) < 2
				return;
			end
			if isscalar(unique([this.space]))
				return;
			end

			spaces = struct( ...
				'structure',		[], ...
				'type',				ni.types.structures.StructureType.Parcel, ...
				'brainStructure',	ni.types.BrainStructure.Unknown, ...
				'space',			'', ...
				'instance',			struct('dataset', {}, 'structure', {}, 'index', {}));
			for i=1:numel(this)
				for j=1:numel(this(i).space.structure)
					structure = this(i).space.structure(j);
					switch structure.type
						case ni.types.structures.StructureType.VoxelSet
							spac	= this(i).space.volume;
							index	= structure.voxelList;
						case ni.types.structures.StructureType.NodeSet
							spac	= structure.numNodes;
							index	= structure.nodeList;
					end
					k = [spaces.type] == structure.type & [spaces.brainStructure] == structure.brainStructure;
					if any(k)
						k(k) = [spaces(k).space] == spac;
					end
					if any(k)
						spaces(k).instance(end+1) = struct( ...
							'dataset',		i, ...
							'structure',	j, ...
							'index',		index);
					else
						spaces(end+1) = struct( ...
							'structure',		structure, ...
							'type',				structure.type, ...
							'brainStructure',	structure.brainStructure, ...
							'space',			spac, ...
							'instance',			struct ( ...
							'dataset',				i, ...
							'structure',			j, ...
							'index',				index)); %#ok<AGROW>
					end
				end
			end
			spaces(1) = [];

			extractions = repmat({cell(0,2)}, size(this));
			for i=1:length(spaces)
				if all(ismember(1:numel(this), [spaces(i).instance.dataset]))
					spaces(i).index = spaces(i).instance(1).index;
					for j=2:length(spaces(i).instance)
						spaces(i).index = intersect(spaces(i).index, spaces(i).instance(j).index);
					end
					if ~isempty(spaces(i).index)
						for j=1:length(spaces(i).instance)
							[~,index] = ismember(spaces(i).index, spaces(i).instance(j).index);
							extractions{spaces(i).instance(j).dataset}(end+1,:) = { ...
								spaces(i).instance(j).structure, index};
						end
					end
				else
					spaces(i).index = [];
				end
			end
			spaces(cellfun(@isempty, {spaces.index})) = [];
			if isempty(spaces)
				error('These datasets have no common space.');
			end

			structure = [spaces.structure];
			for i=1:numel(structure)
				switch structure(i).type
					case ni.types.structures.StructureType.VoxelSet
						structure(i).voxelList = spaces(i).index;
					case ni.types.structures.StructureType.NodeSet
						structure(i).nodeList = spaces(i).index;
				end
			end
			spaces = this(1).space;
			spaces.structure = structure;

			for i=1:numel(this)
				dat = zeros(this(i).dim(1), 0);
				for j=1:size(extractions{i},1)
					[~, datasetIdx] = findStructure(this(i).space, extractions{i}{j,1});
					dat = [dat, this(i).prData(:,datasetIdx{1}(extractions{i}{j,2}))]; %#ok<AGROW>
				end
				s = this(i).surfaceSet;
				o = this(i).renderOptions;
				this(i) = ni.dataset.Dataset(this(i).rows, spaces, dat);
				this(i).surfaceSet = s;
				this(i).renderOptions = o;
			end
		end

		function xyz = getLocation (this)
			xyz = getLocation(this.space);
		end

		function [d,j] = nearestIndex (this, xyz)
			[d, j] = nearestIndex(this.space, xyz);
		end

		function that = concat (this)
			arguments
				this(1,:)	ni.dataset.Dataset
			end

			if ~sameType(this)
				error('ni:dataset:combine', 'These datasets cannot be combined because they have different types.');
			end
			this = commonSpace(this);
			if length(this) < 2
				that = this;
				return;
			end

			rowdim = [this.rows];
			if isTimeSeries(rowdim(1))
				rowdim(1).numPoints = sum([rowdim.numPoints]);
			else
				rowdim(1).map = cat(2, rowdim.map);
			end

			that = ni.dataset.Dataset(rowdim(1), this(1).space, cat(1, this.prData));
			that.surfaceSet = this(1).surfaceSet;
			that.renderOptions = this(1).renderOptions;
		end

		function that = combineStructures (this)
			arguments
				this(1,:)	ni.dataset.Dataset
			end

			if length(this) < 2
				that = this;
				return;
			end

			row = [this.rows];
			if ~isscalar(unique([row.type])) || ~isscalar(unique([row.dim]))
				error('ni:dataset:combine', 'These datasets cannot be combined because they have different rows.');
			end
			if row(1).type == ni.types.dimensions.DimensionType.Labels
				labels = arrayfun(@(x)x.map.label, row, 'UniformOutput', false);
				row(1).map.label = unique(cat(2, labels{:}));
			elseif row(1).type ~= ni.types.dimensions.DimensionType.Maps && ~isscalar(unique([this.rows]))
				error('ni:dataset:combine', 'These datasets cannot be combined because they have different rows.');
			end
			spa = [this.space];
			if ~isscalar(unique([spa.type]))
				error('ni:dataset:combine', 'These datasets cannot be combined because they have different spatial types.');
			end
			if ~isscalar(unique([spa.volume]))
				error('ni:dataset:combine', 'These datasets cannot be combined because they have different volumes.');
			end

			if isBrainModel(spa(1))
				spa(1).structure = cat(2, spa.structure);
			else
				spa(1).parcel = cat(2, spa.parcel);
			end
			that = ni.dataset.Dataset(this(1).rows, spa(1), cat(2, this.prData));
			that.surfaceSet = this(1).surfaceSet;
			that.renderOptions = this(1).renderOptions;
		end

		function [space, varargout] = defaultSpace (this, overlay, mode)
			arguments
				this			ni.dataset.Dataset {mustBeScalarOrEmpty}
				overlay(1,:)	{mustBeA(overlay,["char","cell","string","ni.types.Dataset"])} = ni.dataset.Dataset.empty
				mode(1,1)		string {mustBeMember(mode, ["all","fiducial"])} = "all"
			end

			if isempty(this) && ~isempty(overlay)
				if isa(overlay, 'ni.types.Dataset')
					this = getDataset(overlay);
				else
					this = ni.load.dataset(overlay);
				end
			end

			space = ni.space.surface.Mesh.empty;
			for i=1:length(this)
				sp = ni.space.surface.Mesh.empty;
				s = this(i).space.structure(isSurface(this(i).space.structure));
				for j=1:length(s)
					sp = [sp, findSurface(this(i).surfaceSet, ...
						'numNodes',			s(j).numNodes, ...
						'brainStructure',	s(j).brainStructure, ...
						'fiducial',			mode == "fiducial", ...
						'scalar',			true)]; %#ok<AGROW>
				end
				if ~isempty(sp)
					space = sp;
					break;
				end
			end
			if isempty(space)
				space = ni.space.volume.Slice;
			end

			if nargout > 1
				varargout{1} = ni.space.volume.Volume.empty;
				if ~isempty(this)
					v = find(hasVolumes(this), 1);
					if ~isempty(v)
						varargout{1} = this(v).space.volume;
					end
				end
			end
		end

		function createFile (this, fileName)
			arguments
				this(1,1)		ni.dataset.Dataset
				fileName(1,1)	string = string(missing)
			end

			if isempty(this.source) || strlength(fileName) > 0
				onCreateFile(this, fileName);
			end
		end

		function this = applyMask (this)
			for i=1:numel(this)
				this(i) = extract(this(i), 'Mask', true);
			end
		end

		function that = resample (this, space, method)
			arguments
				this(1,:)		ni.dataset.Dataset
				space(1,1)		{mustBeA(space, ["ni.types.dimensions.BrainModel", "ni.space.volume.Volume", "ni.types.Surface"])}
				method(1,1)		string {mustBeMember(method, ["nearest","linear","spline"])} = "linear"
			end

			if ~isa(space, 'ni.types.dimensions.BrainModel')
				space = brainModel(space);
			end

			that = ni.dataset.Dataset.empty;
			for i=1:length(this)
				if this(i).space == space
					that(i) = copy(this(i));
				else
					dat = ni.dataset.internal.ResampledData(this(i).prData, this(i), space, method);
					that(i) = ni.dataset.Dataset(this(i).rows, space, dat);
					that(i).surfaceSet = this(i).surfaceSet;
					that(i).renderOptions = this(i).renderOptions;
				end
			end
		end

		function [weight, val] = regionWeights (this, space, arg)
			arguments
				this(1,:)		ni.dataset.Dataset
				space(1,1)		{mustBeA(space, ["ni.types.dimensions.BrainModel", "ni.space.volume.Volume", "ni.types.Surface"])}
				arg.row(1,1)	double {mustBeInteger, mustBePositive} = 1
			end

			if ~isa(space, 'ni.types.dimensions.BrainModel')
				space = brainModel(space);
			end

			weight = zeros(length(this), space.dim);
			val = weight;
			for i=1:length(this)
				assert(isMap(this(i)) || isLabel(this(i)), 'The dataset must contain maps or labels.');
				if this(i).space == space
					weight(i,:) = double(this(i).mask);
					val(i,:) = double(this(i).data(arg.row,:));
				else
					D = ni.dataset.Dataset(ni.types.dimensions.Maps("Map"), this(i).space, double(this(i).mask));
					R = resample(D, space);
					weight(i,:) = value(R.data);

					% Codes of labels cannot be interpolated
					if isLabel(this(i))
						method = "nearest";
					else
						method = "linear";
					end
					D.data = double(this(i).data(arg.row,:));
					R = resample(D, space, method);
					val(i,:) = value(R.data);
				end
			end

			weight(isnan(weight) | isnan(val)) = 0;
		end

		function [varargout] = erode (this, mask)
			% ERODE    Erode the dataset mask

			arguments
				this(1,1)		ni.dataset.Dataset
				mask(:,:)		logical = []
			end

			M = maps(this, 'Collapse', false, 'Rows', 1);
			if nargout
				varargout = {erode(M, mask)};
			else
				erode(M, mask);
			end
		end

		function [varargout] = dilate (this, mask)
			% DILATE    Dilate the dataset mask

			arguments
				this(1,1)		ni.dataset.Dataset
				mask(:,:)		logical = []
			end

			M = maps(this, 'Collapse', false, 'Rows', 1);
			if nargout
				varargout = {dilate(M, mask)};
			else
				dilate(M, mask);
			end
		end

		function this = smooth (this, fwhm, arg)
			arguments
				this(1,:)		ni.dataset.Dataset
				fwhm(1,1)		double {mustBeReal, mustBePositive, mustBeFinite}
				arg.Row(1,:)	double {mustBeInteger, mustBePositive} = []
				arg.precomputedDistances(1,:)	ni.space.surface.GeodesicDistances = ni.space.surface.GeodesicDistances.empty
				arg.scaleByNodeArea(1,1)		logical = true
			end

			args = namedargs2cell(rmfield(arg, 'Row'));
			for i=1:length(this)
				this(i) = copy(this(i), "CopyData", true, "Row", arg.Row);
				if isBrainModel(this(i).space)
					smooth(maps(this(i), 'Collapse', false), fwhm, args{:});
				end
			end
		end

		function that = extractVolume (this)
			arguments
				this(1,1)			ni.dataset.Dataset
			end

			structures = isVolume(this.space.structure);
			that = extract(this, 'Structures', structures);
			S = ni.space.volume.Subvolume(this.space.volume, [this.space.structure(structures).voxelList]);
			S = crop(S);
			that.space = brainModel(S);
		end

		function that = extractSurface (this, structure)
			arguments
				this(1,1)			ni.dataset.Dataset
				structure(1,1)		ni.types.BrainStructure {ismember(structure, ["CortexLeft", "CortexRight"])}
			end

			that = extract(this, 'Structures', structure);
		end

		function that = extract (this, arg)
			arguments
				this(1,1)			ni.dataset.Dataset
				arg.Rows(1,:)		{mustBeNumericOrLogical} = []
				arg.Columns(1,:)	{mustBeNumericOrLogical} = []
				arg.Structures(1,:)	{mustBeA(arg.Structures,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
				arg.Parcels(1,:)	{mustBeA(arg.Parcels,["numeric","logical","char","string","cell"])} = []
				arg.Mask(1,1)		logical = false
			end

			row = this.rows;
			arg.Rows = index2logical(arg.Rows, this.dim(1));
			if isTimeSeries(this)
				row.numPoints = sum(arg.Rows);
			else
				row.map = row.map(arg.Rows);
			end

			arg.Columns = index2logical(arg.Columns, this.dim(2));
			if ~isempty(arg.Structures)
				arg.Columns(~this.structure(arg.Structures)) = false;
			end
			if ~isempty(arg.Parcels)
				arg.Columns(~this.parcel(arg.Parcels)) = false;
			end
			if arg.Mask
				arg.Columns(~this.mask) = false;
			end
			if ~any(arg.Columns)
				that = ni.dataset.Dataset.empty;
				return;
			end

			maskedSpace = this.space;
			if isParcel(maskedSpace)
				maskedSpace.parcel = maskedSpace.parcel(arg.Columns);
			else
				[structure, datasetIdx] = findStructure(this.space, []);
				msk = cellfun(@(x)arg.Columns(x), datasetIdx, 'UniformOutput', false);
				valid = true(size(msk));
				for i=1:length(structure)
					if any(msk{i})
						if isVolume(structure(i))
							structure(i).voxelList = structure(i).voxelList(msk{i});
						else
							structure(i).nodeList = structure(i).nodeList(msk{i});
						end
					else
						valid(i) = false;
					end
				end
				maskedSpace.structure = structure(valid);
			end

			that		= copy(this);
			that.source(:) = [];
			that.rows	= row;
			that.space	= maskedSpace;
			that.dim	= [row.dim, maskedSpace.dim];
			that.prData	= slice(this.prData, arg.Rows, arg.Columns);
		end

		function M = maps (this, arg)
			arguments
				this(1,1)			ni.dataset.Dataset
				arg.Structures(1,:)	{mustBeA(arg.Structures,["numeric","logical","char","string","cell","ni.types.BrainStructure"])} = []
				arg.Rows(1,:)		double {mustBeInteger, mustBePositive} = []
				arg.Collapse(1,1)	logical = true
			end

			arg.Rows = index2index(arg.Rows, this.dim(1));
			if isempty(arg.Rows)
				M = ni.dataset.MapGroup.empty;
				return;
			end

			[structure, index] = findStructure(this.space, arg.Structures);
			if isempty(structure)
				M = ni.dataset.MapGroup.empty;
				return;
			end

			if arg.Collapse
				structure = {structure};
				index = {[index{:}]};
			else
				structure = num2cell(structure);
			end

			M = ni.dataset.MapGroup(this, arg.Rows, structure, index);
		end

		function M = map (this, varargin)
			M = maps(this, varargin{:});
			if isempty(M)
				M = ni.dataset.Map.empty;
			else
				M = M.map;
			end
		end

		function that = slice (this, arg)
			arguments
				this(1,1)	ni.dataset.Dataset
				arg.?ni.space.volume.Slice
			end

			if ~hasVolumes(this)
				error('This dataset has no volumes: you cannot create a slice from it.');
			end
			arg = namedargs2cell(arg);
			S = slice(this.space.volume, arg{:});
			that = resample(this, S);
		end

		function [varargout] = structureFcn (dataset, fcn, data)
			%STRUCTUREFCN     Apply a function to each brain structure in the dataset

			arguments
				dataset(1,1)		ni.dataset.Dataset
				fcn(1,1)			function_handle
			end

			arguments (Repeating)
				data(:,:)			{mustBeNumericOrLogical}
			end

			if ~hasBrainModel(dataset)
				error("You can apply a brain-structure function only to datasets which hold brain models.");
			end
			for i=1:length(data)
				assert(isequal(size(data{i}), dataset.dim), "Invalid matrix dimensions: should have the same dimensions as the dataset.");
			end

			nres	= length(data);
			dtype	= string(cellfun(@class, data, 'UniformOutput', false));
			dsetIdx	= indices(dataset, 'Collapse', false);
			vol		= isVolume(dataset.space.structure);
			for i=1:length(vol)
				if vol(i)
					mapIdx	= dataset.space.structure(i).voxelList;
					siz		= dataset.space.volume.numVoxels;
				else
					mapIdx	= dataset.space.structure(i).nodeList;
					siz		= [dataset.space.structure(i).numNodes, 1];
				end
				sdata = createData(dtype, siz);
				for r=1:dataset.dim(1)
					for j=1:nres
						sdata{j}(mapIdx) = data{j}(r,dsetIdx{i});
					end
					[sdata{:}] = fcn(sdata{:});
					for j=1:nres
						data{j}(r,dsetIdx{i})	= sdata{j}(mapIdx);
					end
				end
			end
			varargout = data;
		end

		function [avgD, varargout] = mean (this)
			if isempty(this)
				avgD = this;
				if nargout > 1
					varargout = {this};
				end
				return
			elseif isscalar(this)
				avgD = copy(this, CopyData=true);
				if nargout > 1
					varargout{1} = ni.dataset.Dataset(this.rows, this.space, zeros(this.dim));
				end
				return;
			end

			assert(sameSpace(this), 'Datasets are not in the same space.');
			assert(length(unique(arrayfun(@(x)x.dim(1), this))) < 2, 'Datasets have different dimensions.');
			n = length(this);

			if nargout < 2
				avg = 0;
				for i=1:n
					avg = avg + (value(this(i).data) - avg) ./ i;
				end
				avgD = ni.dataset.Dataset(this(1).rows, this(1).space, avg);
			else
				avg = 0;
				std = 0;
				for i=1:n
					delta2 = value(this(i).data);
					delta = delta2 - avg;
					avg = avg + delta ./ i;
					delta2 = delta2 - avg;
					std = std + delta .* delta2;
				end
				clear delta delta2
				std = sqrt(std / (n - 1));
				avgD = ni.dataset.Dataset(this(1).rows, this(1).space, avg);
				varargout{1} = ni.dataset.Dataset(this(1).rows, this(1).space, std);
			end
		end
	end

	methods (Access = public)
		function that = copy (this, arg)
			arguments
				this				ni.dataset.Dataset
				arg.CopyData(1,1)	logical = false
				arg.DataType(1,1)	datatype
				arg.Rows(1,:)		{mustBeNumericOrLogical} = []
			end

			that = this;
			for i=1:numel(this)
				row = this(i).rows;
				row2 = index2logical(arg.Rows, this(i).dim(1));
				if isTimeSeries(this(i))
					row.numPoints = sum(row2);
				else
					row.map = row.map(row2);
				end
				if arg.CopyData
					dat = this(i).prData(row2,:);
					if isfield(arg, 'DataType')
						dat = apply(arg.DataType, dat);
					end
					that(i) = ni.dataset.Dataset(row, this(i).space, dat);
				elseif all(row2)
					that(i) = ni.dataset.Dataset(row, this(i).space, this(i).prData);
					that(i).source = this(i).source;
				else
					that(i) = ni.dataset.Dataset(row, this(i).space, slice(this(i).prData, row2, ':'));
					that(i).source = this(i).source;
				end
				that(i).prMask = this(i).prMask;
				that(i).surfaceSet = this(i).surfaceSet;
				that(i).renderOptions = this(i).renderOptions;
			end
		end

		function save (this, fileName)
			arguments
				this(1,1)		ni.dataset.Dataset
				fileName(1,1)	string = string(missing)
			end

			if isempty(this.source) && ismissing(fileName)
				error("This dataset has no associated source. Specify a file name to save to.");
			end
			if ~ismissing(fileName)
				createFile(this, fileName);
			end
			save(this.source);
		end

		function that = applyThreshold (this, thresh, arg)
			arguments
				this(1,:)					ni.dataset.Dataset
				thresh(1,1)					double {mustBeReal, mustBeNonNan}
				arg.minClusterExtent(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
				arg.extrapolate(1,1)		logical = false
			end

			if any(isLabel(this))
				error('You cannot threshold label data.');
			end
			that = ni.dataset.Dataset.empty;
			for i=1:length(this)
				dat = ni.dataset.internal.ThresholdedData(this(i).prData, this(i), thresh, ...
					'minClusterExtent', arg.minClusterExtent, ...
					'extrapolate', arg.extrapolate, ...
					true);
				that(i) = ni.dataset.Dataset(this(i).rows, this(i).space, dat, true);
			end
		end

		function this = applyTransform (this, mat)
			arguments
				this(1,:)	ni.dataset.Dataset
				mat(4,4)	double {mustBeReal, mustBeFinite}
			end

			for i=1:length(this)
				sp = this(i).space;
				sp.volume.matrix = mat * sp.volume.matrix;
				this(i) = ni.dataset.Dataset(this(i).rows, sp, this(i).data);
			end
		end

		function [clu, varargout] = clusterize (this, arg)
			arguments
				this(1,1)			ni.dataset.Dataset
				arg.Row(1,1)		double {mustBeInteger, mustBePositive} = 1
			end

			mustBeLessThanOrEqual(arg.Row, this.dim(1));
			G = getGeometry(this.space);
			dat = this.prData(arg.Row,:);
			dat(~this.mask) = NaN;
			if nargout <= 1
				clu = clusterize(G, dat);
			else
				[clu, varargout{1}] = clusterize(G, dat);
			end
		end

		function peak = peaks (this, arg)
			arguments
				this(1,1)			ni.dataset.Dataset
				arg.Row(1,1)		double {mustBeInteger, mustBePositive} = 1
			end

			mustBeLessThanOrEqual(arg.Row, this.dim(1));
			G = getGeometry(this.space);
			dat = this.prData(arg.Row,:);
			dat(~this.mask) = NaN;
			peak = peaks(G, dat);
		end

		function [clu, peak] = watershed (this, peak, arg)
			arguments
				this(1,1)			ni.dataset.Dataset
				peak				double {mustBeInteger, mustBePositive} = []
				arg.Row(1,1)		double {mustBeInteger, mustBePositive} = 1
			end

			mustBeLessThanOrEqual(arg.Row, this.dim(1));
			G = getGeometry(this.space);
			dat = this.prData(arg.Row,:);
			dat(~this.mask) = NaN;
			[clu, peak] = watershed(G, dat, peak);
		end

		function b = borders (this, arg)
			arguments
				this(1,1)			ni.dataset.Dataset
				arg.Row(1,1)		double {mustBeInteger, mustBePositive} = 1
			end

			mustBeLessThanOrEqual(arg.Row, this.dim(1));
			G = getGeometry(this.space);
			dat = this.prData(arg.Row,:);
			if this.type == ni.types.DatasetType.Label
				dat(~this.mask) = 0;
			else
				dat = double(dat);
				dat(~this.mask) = NaN;
			end
			b = borders(G, dat);
		end

		function C = clusterization (this, options, arg)
			arguments
				this(1,1)	ni.dataset.Dataset
				options		ni.dataset.cluster.ClusterizationOptions {mustBeScalarOrEmpty} = ni.dataset.cluster.ClusterizationOptions.empty
				arg.?ni.dataset.cluster.ClusterizationOptions
			end

			if isempty(this.prClusterization)
				this.prClusterization = ni.dataset.cluster.Clusterization(this);
			end
			if ~isempty(options)
				this.prClusterization.options = options;
			end
			fn = fieldnames(arg);
			for i=1:length(fn)
				this.prClusterization.options.(fn{i}) = arg.(fn{i});
			end
			C = this.prClusterization;
		end
	end

	methods (Hidden)
		function dat = getRenderData (this)
			if isempty(this.prRenderData)
				this.prRenderData = applyThresholds(this.renderOptions, this);
			end
			dat = this.prRenderData;
		end
	end

	methods (Access = protected)
		function this = onSetSurfaceSet (this, surfaceSet)
			if isBrainModel(this.space)
				j = isSurface(this.space.structure);
				if any(j)
					[this.space.structure(j).surfaceSet] = deal(surfaceSet);
				end
			elseif isParcel(this.space)
				j = isSurface(this.space.parcel);
				if any(j)
					[this.space.parcel(j).surfaceSet] = deal(surfaceSet);
				end
			end
		end

		function this = onSetRenderOptions (this, options)
			if this.type ~= ni.types.DatasetType.Label ...
					&& (this.renderOptions.threshold ~= options.threshold ...
					|| this.renderOptions.minClusterExtent ~= options.minClusterExtent)
				this.prRenderData(:) = [];
			elseif ~isempty(this.prRenderData) && this ~= this.prRenderData
				dat = this.prRenderData;
				row = dat.renderOptions.row;
				dat.renderOptions = options;
				dat.renderOptions.row = row;
			end
			this = onSetRenderOptions@ni.types.Dataset(this, options);
		end

		function ref = onGetReference (this)
			if this.type == ni.types.DatasetType.Label
				ref = ni.reference.dataset.Label(this);
			elseif this.type == ni.types.DatasetType.TimeSeries
				ref = ni.reference.dataset.TimeSeries(this);
			else
				ref = ni.reference.dataset.Map(this);
			end
		end

		function flag = onHasBrainModel (this)
			flag = reshape(isBrainModel([this.space]), size(this));
		end

		function flag = onHasVolumes (this)
			spaceDim = [this.space];
			flag = isBrainModel(spaceDim);
			if any(flag)
				flag(flag) = hasVolumes(spaceDim(flag));
			end
			flag = reshape(flag, size(this));
		end

		function flag = onHasSurfaces (this)
			spaceDim = [this.space];
			flag = isBrainModel(spaceDim);
			if any(flag)
				flag(flag) = hasSurfaces(spaceDim(flag));
			end
			flag = reshape(flag, size(this));
		end

		function flag = onHasParcels (this)
			flag = reshape(isParcel([this.space]), size(this));
		end

		function onFlush (this)
			flush(this.source);
			this.prRenderData(:) = [];
			this.prClusterization(:) = [];
		end

		function onCreateFile (this, fileName)
			if ~(strlength(fileName) > 0)
				fileName = "dataset.nii";
			end
			if endsWith(fileName, [".nii", ".nii.gz"])
				if isempty(this.source) || ~isa(this.source, 'ni.image.nifti.NiftiFile')
					this.source = ni.image.nifti.NiftiFile(fileName, this);
				else	% Preserve header (set same format as previous source)
					this.source = ni.image.nifti.NiftiFile(fileName, this, this.source.header);
				end
			elseif endsWith(fileName, ".gii")
				this.source = ni.image.gifti.GiftiFile(fileName, this);
			else
				[~,~,extension] = fileparts(fileName);
				error("Cannot save a dataset to a file with '%s' extension: unknown format.", extractAfter(extension,1));
			end
		end

		function mask = getMask (this)
			if isempty(this.prMask)
				mask = this.defaultMask;
			else
				mask = this.prMask;
			end
		end

		function setMask (this, mask)
			dmask = this.defaultMask;
			mask(~dmask) = false;
			if all(mask == dmask)
				mask = [];
			end
			if ~isequal(this.prMask, mask)
				this.prMask = mask;
				notify(this, 'DataChanged');
			end
		end
	end

	methods (Access = ?ni.image.ImageFile)
		function replaceData (this, dat)
			this.prData = dat;
		end
	end

	methods (Access = private)
		function dataChanged (this, ~, ~)
			this.prRenderData(:) = [];
			notify(this, 'DataChanged');
		end

		function parcel = filterParcels (this, parcel)
			if ~isParcel(this.space)
				error('The specified structure(s) are not in the dataset.');
			end
			if ischar(parcel) || iscell(parcel) || isstring(parcel)
				[ex, idx] = ismember(string(parcel), [this.space.parcel.name]);
				if ~all(ex)
					error('The specified parcel(s) are not in the dataset.');
				end
				parcel = false(size(this.space.parcel));
				parcel(idx) = true;
			else
				parcel = index2logical(parcel, length(this.space.parcel));
			end
		end
	end
end

function index = index2index (index, dim)
	if isempty(index)
		index = 1:dim;
	elseif islogical(index)
		assert(length(index) == dim, "Array dimension mismatch.");
		index = find(index);
	else
		mustBeInteger(index);
		mustBePositive(index);
		mustBeLessThanOrEqual(index, dim);
	end
end

function mask = index2logical (mask, dim)
	if isempty(mask)
		mask = true(1, dim);
	elseif islogical(mask)
		assert(length(mask) == dim, "Array dimension mismatch.");
	else
		mustBeInteger(mask);
		mustBePositive(mask);
		mustBeLessThanOrEqual(mask, dim);
		idx = false(1, dim);
		idx(mask) = true;
		mask = idx;
	end
end

function data = createData (type, dim)
	data = cell(size(type));
	for i=1:length(type)
		switch type(i)
			case "logical"
				data{i} = false(dim);
			case {"single","double"}
				data{i} = NaN(dim, type(i));
			otherwise
				data{i} = zeros(dim, type(i));
		end
	end
end
