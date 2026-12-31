classdef (Abstract) ImageFile < matlab.mixin.Heterogeneous & matlab.mixin.Copyable
	properties (GetAccess = public, SetAccess = protected)
		file(1,:)			string
		format(1,1)			string = "unknown"
		readOnly(1,1)		logical
	end
	
	properties (GetAccess = public, SetAccess = private)
		loaded(1,1)			logical = false
	end
	
	methods (Access = protected, Static, Sealed)
		function this = getDefaultScalarElement
			this = ni.image.nifti.NiftiFile;
		end
	end
	
	methods (Access = protected)
		function this = ImageFile (format, varargin)
			this.format = format;
			fileObj = string.empty;
			dataset = ni.dataset.Dataset.empty;
			mesh = ni.space.surface.Mesh.empty;
			for i=1:length(varargin)
				if ischar(varargin{i}) || isstring(varargin{i}) || iscellstr(varargin{i})
					fileObj = [fileObj, string(varargin{i})]; %#ok<AGROW>
				elseif isa(varargin{i}, 'ni.dataset.Dataset')
					if isempty(dataset)
						dataset = varargin{i}(:)';
					else
						dataset = [dataset, varargin{i}(:)']; %#ok<AGROW>
					end
				elseif isa(varargin{i}, 'ni.space.surface.Mesh')
					mesh = [mesh, varargin{i}(:)']; %#ok<AGROW>
				else
					processConstructorArg(this, i, varargin{i});
				end
			end
			if ~isempty(fileObj)
				this.file = fileObj(1);
				for i=2:numel(fileObj)
					this(i) = copy(this(1)); %#ok<AGROW>
					this(i).file = fileObj(i); %#ok<AGROW>
				end
			end
			if ~isempty(dataset)
				assert(length(dataset) == length(this), "Matrix dimensions must agree.");
				[this.loaded] = deal(true);
				for i=1:length(this)
					dat = onSaveDataset(this(i), dataset(i));
					replaceData(dataset(i), dat);
				end
			elseif ~isempty(mesh)
				assert(length(mesh) == length(this), "Matrix dimensions must agree.");
				[this.loaded] = deal(true);
				for i=1:length(this)
					onSaveSurface(this(i), mesh(i));
				end
			end
		end
	end
	
	methods (Access = public, Sealed)
		function load (this)
			for i=1:numel(this)
				if ~this(i).loaded
					reload(this(i));
				end
			end
		end
		
		function reload (this)
			for i=1:numel(this)
				if ~isempty(this(i).file) && isfile(this(i).file)
					onLoad(this(i), stream.reader(this(i).file));
				end
			end
		end
		
		function this = save (this, file)
			arguments
				this		ni.image.ImageFile
				file		string = string.empty
			end

			for i=1:numel(this)
				try %#ok<TRYNC>
					load(this(i)); %#ok<LOAD>
				end
				if nargin < 2
					F = this(i).file;
				elseif isscalar(file)
					F = file;
				else
					F = file(i);
				end
				onSave(this(i), F);
				this(i).file = F;
			end
		end
		
		function flush (this)
			for i=1:numel(this)
				if this(i).loaded
					onFlush(this(i));
				end
			end
		end
		
		function types = imageTypes (this)
			if isempty(this)
				types = ni.image.ImageType.empty;
			elseif isscalar(this)
				types = onImageTypes(this);
			else
				types = arrayfun(@onImageTypes, this, 'UniformOutput', false);
			end
		end

		function flag = contains (this, requestedTypes)
			requestedTypes = ni.image.ImageType.get(requestedTypes);
			actualTypes = imageTypes(this);
			if iscell(actualTypes)
				flag = cellfun(@doesContain, actualTypes);
			else
				flag = doesContain(actualTypes);
			end
			
			function flag = doesContain (actualTypes)
				flag = any(ismember(actualTypes, requestedTypes));
			end
		end
		
		function flag = hasVolumes (this)
			flag = contains(this, ni.image.ImageType.Volume);
		end
		
		function flag = hasPointset (this)
			flag = contains(this, ni.image.ImageType.Pointset);
		end
		
		function flag = hasTriangulation (this)
			flag = contains(this, ni.image.ImageType.Triangulation);
		end
		
		function flag = hasSurface (this)
			flag = contains(this, ni.image.ImageType.Surface);
		end
		
		function flag = hasSurfaceData (this)
			flag = contains(this, ni.image.ImageType.SurfaceData);
		end
		
		function flag = hasParcels (this)
			flag = contains(this, ni.image.ImageType.Parcels);
		end
		
		function flag = hasDataset (this)
			flag = cellfun(@hasDataset, arrayfun(@imageTypes, this, 'UniformOutput', false));
		end
		
		function flag = hasMap (this)
			flag = contains(this, ni.image.ImageType.Map);
		end
		
		function flag = hasTimeSeries (this)
			flag = contains(this, ni.image.ImageType.TimeSeries);
		end
		
		function flag = hasLabels (this)
			flag = contains(this, ni.image.ImageType.Labels);
		end
		
		function flag = hasConnectivity (this)
			flag = contains(this, ni.image.ImageType.Connectivity);
		end
		
		function D = dataset (this, surfaceSet)
			arguments
				this(1,:)		ni.image.ImageFile
				surfaceSet(1,1)	ni.reference.surface.SurfaceSet = ni.reference.surface.SurfaceSet
			end

			if ~isscalar(unique([this.format]))
				error('ni:image:format', 'Cannot load a dataset from multiple file formats simultaneously.');
			end
			D = onLoadDataset(this, surfaceSet);
			[D.surfaceSet] = deal(surfaceSet);
		end
		
		function S = surface (this, surfaceSet)
			arguments
				this(1,:)		ni.image.ImageFile
				surfaceSet(1,1)	ni.reference.surface.SurfaceSet = ni.reference.surface.SurfaceSet
			end

			if ~isscalar(unique([this.format]))
				error('ni:image:format', 'Cannot load a surface from multiple file formats simultaneously.');
			end
			S = onLoadSurface(this, surfaceSet);
		end
		
		function C = contents (this, surfaceSet)
			arguments
				this(1,:)		ni.image.ImageFile
				surfaceSet(1,1)	ni.reference.surface.SurfaceSet = ni.reference.surface.SurfaceSet
			end

			if ~isscalar(unique([this.format]))
				error('ni:image:format', 'Cannot load contents from multiple file formats simultaneously.');
			end
			hasDataset = any(contains(this, [ni.image.ImageType.Map, ni.image.ImageType.TimeSeries, ni.image.ImageType.Labels]));
			if any(hasPointset(this))
				C = onLoadSurface(this, surfaceSet);
				if hasDataset
					add(surfaceSet, C);
					C = onLoadDataset(this, surfaceSet);
					[C.surfaceSet] = deal(surfaceSet);
					[C.source] = deal(this);
				end
			elseif hasDataset
				C = onLoadDataset(this, surfaceSet);
				[C.surfaceSet] = deal(surfaceSet);
				[C.source] = deal(this);
			else
				error('ni:image:contents', 'Don''t know what kind of contents to extract from this file.');
			end
		end
	end
	
	methods (Access = protected)
		function processConstructorArg (~, index, ~)
			error("Invalid argument at position %d.", index);
		end
		
		function onFlush (~)
		end
		
		function onLoad (this, ~)
			this.loaded = true;
		end
		
		function onSave (~)
		end

		function type = onImageTypes (~)
			type = ni.dataset.DatasetType.empty;
		end
		
		function onLoadDataset (~, ~)
			error('ni:image:format', 'Cannot load a dataset from this file format.');
		end
		
		function dat = onSaveDataset (~, ~) %#ok<STOUT>
			error('ni:image:format', 'Cannot save a dataset to this file format.');
		end
		
		function onLoadSurface (~, ~)
			error('ni:image:format', 'Cannot load a surface from this file format.');
		end
		
		function onSaveSurface (~, ~)
			error('ni:image:format', 'Cannot save a surface to this file format.');
		end
	end
end
