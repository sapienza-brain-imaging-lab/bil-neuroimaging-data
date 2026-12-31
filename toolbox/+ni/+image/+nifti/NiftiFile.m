classdef NiftiFile < ni.image.ImageFile
	properties (Access = public, Dependent, AbortSet)
		header(1,1)			ni.image.nifti.NiftiHeader
	end

	properties (GetAccess = public, SetAccess = private, Dependent)
		data
	end

	properties (Access = public, Dependent, AbortSet)
		label(1,:)			ni.types.Label
	end

	properties (Access = private)
		niftiHeader(1,1)	ni.image.nifti.NiftiHeader
		niftiData			= []
		niftiLabel			= ni.types.Label.empty
	end

	methods
		function this = NiftiFile (varargin)
			this = this@ni.image.ImageFile("NIFTI", varargin{:});
		end

		function header = get.header (this)
			load(this); %#ok<LOAD>
			header = this.niftiHeader;
		end

		function set.header (this, header)
			if ~isequal(header.numVoxels, this.niftiHeader.numVoxels) ...
					|| header.dataType ~= this.niftiHeader.dataType
				error("You cannot change the dimensions and data type of a NIFTI header. Create a new image instead.");
			end
			this.niftiHeader = header;
			if ~isempty(this.niftiData)
				this.niftiData.slope = header.slope;
				this.niftiData.intercept = header.intercept;
			end
		end

		function label = get.label (this)
			load(this); %#ok<LOAD>
			label = this.niftiLabel;
		end

		function set.label (this, label)
			this.niftiLabel = label;
		end

		function dat = get.data (this)
			load(this); %#ok<LOAD>
			if isempty(this.niftiData)
				this.niftiData = data.buffer(this.niftiHeader.numVoxels, this.niftiHeader.dataType); %#ok<PROP>
				this.niftiData = scale(this.niftiData, this.niftiHeader.slope, this.niftiHeader.intercept);
			end
			dat = this.niftiData;
		end
	end

	methods (Access = public, Sealed)
		function flag = isCifti (this)
			load(this); %#ok<LOAD>
			flag = false(size(this));
			for i=1:numel(this)
				flag(i) = ~isempty(this(i).niftiHeader.extension) && any([this(i).niftiHeader.extension.code] == "CIFTI");
			end
		end
	end

	methods (Access = protected)
		function processConstructorArg (this, index, arg)
			try
				this.niftiHeader = arg;
			catch
				processConstructorArg@ni.image.ImageFile(this, index, arg);
			end
		end

		function onLoad (this, source)
			this.niftiHeader = ni.image.nifti.NiftiHeader.load(this.file, source);
			this.readOnly = this.niftiHeader.format == "Analyze";
			readLabels(this);
			loadData(this, source);
			onLoad@ni.image.ImageFile(this, source);
		end

		function loadData (this, source)
			dtype = this.niftiHeader.dataType;
			ddim  = this.niftiHeader.numVoxels;
			offs  = this.niftiHeader.vox_offset;
			endn  = this.niftiHeader.endianness;
			if endsWith(this.file, ".hdr")
				[p,f] = fileparts(this.file);
				source = fullfile(p, f + "img");
				if ~isfile(source)
					throwAsCaller(MException('MATLAB:FileIO:FileNotFound', 'File not found: ''%s''.', source));
				end
			elseif nargin == 1
				source = stream.reader(this.file);
			end
			this.niftiData = data.stream(source, dtype, ddim, offs, this.readOnly, endn); %#ok<PROPLC>
			this.niftiData = scale(this.niftiData, this.niftiHeader.slope, this.niftiHeader.intercept);
		end

		function onSave (this, file)
			saveLabels(this, file);
			if isa(this.data, 'data.view.ScaledDataView')
				this.niftiHeader.slope = this.niftiData.slope;
				this.niftiHeader.intercept = this.niftiData.intercept;
			else
				this.niftiHeader.slope = 1;
				this.niftiHeader.intercept = 0;
			end
			dest = stream.writer(file);
			save(this.niftiHeader, dest);
			saveData(this, file, dest);
		end

		function saveData (this, file, dest)
			rawData = value(this.niftiData.dataSource);
			[p,f,extension] = fileparts(file);
			switch extension
				case ".hdr"
					dataFile = fullfile(p, f + ".img");
					rawData = [zeros(this.niftiHeader.vox_offset, 1, 'uint8'); typecast(rawData(:), 'uint8')];
					dest = stream.writer(dataFile);
					save(dest, rawData);
				otherwise
					write(dest, rawData(:));
			end
		end

		function onFlush (this)
			if ~isempty(this.niftiData)
				flush(this.niftiData);
			end
		end

		function type = onImageTypes (this)
			ciftiExt = this.niftiHeader.extension(strcmp([this.niftiHeader.extension.code], "CIFTI"));
			if isempty(ciftiExt)	% Normal NIFTI image
				if length(this.niftiHeader.numVoxels) > 3
					nt = this.niftiHeader.numVoxels(4);
				else
					nt = 1;
				end
				type = ni.image.ImageType.empty;
				if this.niftiHeader.intent.code == ni.image.IntentType.NONE
					if nt == 1
						type = [ni.image.ImageType.Volume, ni.image.ImageType.Map];
					else
						type = [ni.image.ImageType.Volume, ni.image.ImageType.TimeSeries];
					end
				elseif nt == 1
					if this.niftiHeader.intent.code <= ni.image.IntentType.ESTIMATE
						type = [ni.image.ImageType.Volume, ni.image.ImageType.Map];
					elseif any(this.niftiHeader.intent.code == [ni.image.IntentType.LABEL, ni.image.IntentType.NEURONAME])
						type = [ni.image.ImageType.Volume, ni.image.ImageType.Map];
					elseif this.niftiHeader.intent.code == ni.image.IntentType.POINTSET
						type = ni.image.ImageType.Pointset;
					elseif this.niftiHeader.intent.code == ni.image.IntentType.TRIANGLE
						type = ni.image.ImageType.Triangulation;
					elseif this.niftiHeader.intent.code == ni.image.IntentType.SHAPE
						type = [ni.image.ImageType.SurfaceData, ni.image.ImageType.Map];
					end
				elseif this.niftiHeader.intent.code == ni.image.IntentType.TIME_SERIES
					type = [ni.image.ImageType.Volume, ni.image.ImageType.TimeSeries];
				end
			else	% CIFTI image: it depends on its dimensions
				type = ni.image.ImageType.empty;
				brainModel = isBrainModel(ciftiExt.dimension);
				if sum(brainModel) > 1
					type(end+1) = ni.image.ImageType.Connectivity;
				end
				if any(hasVolumes(ciftiExt.dimension(brainModel)))
					type(end+1) = ni.image.ImageType.Volume;
				end
				if any(hasSurfaces(ciftiExt.dimension(brainModel)))
					type(end+1) = ni.image.ImageType.SurfaceData;
				end
				if any(isParcel(ciftiExt.dimension))
					type(end+1) = ni.image.ImageType.Parcels;
				end
				if any(isMap(ciftiExt.dimension))
					type(end+1) = ni.image.ImageType.Map;
				end
				if any(isLabel(ciftiExt.dimension))
					type(end+1) = ni.image.ImageType.Labels;
				end
				if any(isTimeSeries(ciftiExt.dimension))
					type(end+1) = ni.image.ImageType.TimeSeries;
				end
			end
		end

		function D = onLoadDataset (this, ~)
			cifti = isCifti(this);
			if any(cifti)
				D = ni.dataset.Dataset.empty;
				for i=1:length(this)
					D(i) = cifti2dataset(this(i));
					D(i).source = this(i);
				end
			elseif hasVolumes(this)
				D = nifti2dataset(this);
			else
				D = ni.dataset.Dataset.empty;
			end
		end

		function dat = onSaveDataset (this, D)
			cifti = any(endsWith(this.file, [".dscalar.nii", ".dtseries.nii", ".dlabel.nii"] + ["", ".gz"]'));
			if ~cifti && isa(D.space, 'ni.types.dimensions.BrainModel')
				s = D.space.structure;
				if isscalar(s) && isVolume(s) && ...
						isequal(sort(s.voxelList), 1:prod(D.space.volume.numVoxels))
					dat = dataset2nifti(this, D);
					return;
				end
			end
			dat = dataset2cifti(this, D);
		end
	end

	methods (Access = private)
		function [dat, siz, name, space, labels] = combineNiftiData (this, dim)
			if isscalar(this)
				siz  = [this(1).niftiHeader.numVoxels, 1, 1, 1, 1];
				ndim = max(4, find(any(siz > 1, 1), 1, 'last'));
				siz  = siz(1:ndim);
				name = this(1).niftiHeader.description;
				dat  = this.data;
			else
				intent = arrayfun(@(x)x.niftiHeader.intent.code, this);
				if length(unique(double(intent))) > 1
					error('ni:nifti:combine', 'These images cannot be combined because they have incompatible intent types.');
				end

				dims = arrayfun(@(x)x.niftiHeader.numVoxels, this, 'UniformOutput', false);
				ndim = max([4, cellfun(@length, dims)]);
				siz = ones(length(dims), ndim);
				for i=1:length(dims)
					siz(i,1:length(dims{i})) = dims{i};
				end
				ndim = max(4, find(any(siz > 1, 1), 1, 'last'));
				diffDim = find(any(diff(siz(1:ndim),1,1),1));

				if nargin > 1 && ~isempty(dim)
					if ~isempty(diffDim) && ~isequal(diffDim, dim)
						error('ni:nifti:combine', 'These images cannot be combined because they have incompatible dimensions.');
					end
				else
					if isscalar(diffDim) && diffDim > 3 && diffDim == ndim
						dim = diffDim;
					elseif ~isempty(diffDim)
						error('ni:nifti:combine', 'These images cannot be combined because they have incompatible dimensions.');
					elseif ndim > 4
						dim = ndim;
					else
						dim = 4;
					end
				end

				if dim > ndim
					siz  = [siz, ones(length(dims), dim-ndim)];
				end
				name = arrayfun(@(x,n)repmat(x.niftiHeader.description,n,1), this', siz(:,dim), 'UniformOutput', false);
				name = cat(1, name{:});

				finalSiz = siz(1,:);
				finalSiz(dim) = sum(siz(:,dim));
				siz = finalSiz;
				dat = cat(dim, this.data);
			end

			head = this(1).niftiHeader;
			if isempty(head.sform)
				space = head.qform;
			else
				space = head.sform;
			end

			if this(1).niftiHeader.intent.code == ni.image.IntentType.LABEL
				labels = unique([this.niftiLabel]);
			else
				labels = ni.types.Label.empty;
			end
		end

		function D = nifti2dataset (this)
			[dat, siz, ~, space, labels] = combineNiftiData(this);
			siz = [prod(siz(1:3)), siz(4), prod(siz(5:end))]; % nVoxels, nTimePoints, nMaps
			if siz(2) > 1 && siz(3) > 1
				error('Multiple time series are not supported yet for datasets.');
			end

			% Multiple maps have the same description
			name = this(1).niftiHeader.description;
			if siz(3) > 1
				name = name + " " + (1:siz(3));
			end

			if siz(2) > 1 % Time series
				if ~isempty(labels)
					error('A time series of label maps is not supported.');
				end
				dimension1 = ni.types.dimensions.Series;
				dimension1.start = this(1).niftiHeader.timeOffset;
				dimension1.step = this(1).niftiHeader.sliceTiming.repetitionTime;
				dimension1.unit = ni.types.dimensions.SeriesUnit.Seconds;
				dimension1.numPoints = siz(2);
			else
				if isempty(labels) && this.header.intent.code ~= ni.image.IntentType.LABEL
					dimension1 = ni.types.dimensions.Maps;
					dimension1.map = ni.types.Map(name);
				else
					dimension1 = ni.types.dimensions.Labels;
					dimension1.map = ni.types.LabelMap(name, labels);
				end
			end

			dimension2 = ni.types.dimensions.BrainModel;
			dimension2.volume = space;
			dimension2.structure = ni.types.structures.VoxelSet;
			dimension2.structure.voxelList = 1:siz(1);

			siz = [siz(1), siz(2) * siz(3)];
			if isa(dat, 'data.view.ScaledDataView')
				dat = scale(dat.dataSource, dat.slope, dat.intercept, siz, dat.dataType);
			else
				dat = reshape(dat, siz);
			end
			D = ni.dataset.Dataset(dimension1, dimension2, dat');
			D.source = this;
		end

		function D = cifti2dataset (this)
			ciftiExt	= this.niftiHeader.extension([this.niftiHeader.extension.code] == "CIFTI");
			dimension	= ciftiExt.dimension;
			dataSize	= [ciftiExt.dimension.dim];
			dat			= this.data;
			dat			= scale(dat.dataSource, dat.slope, dat.intercept, dataSize, dat.dataType);
			bmodel		= isBrainModel(dimension);
			if length(dimension) > 2
				error('Dataset with more than two dimensions are not supported.');
			end
			if sum(bmodel) > 1
				error('Dataset with more than one BrainModel dimensions are not supported.');
			end
			if bmodel(1)
				dimension = dimension([2,1]);
				dat = dat';
			end
			if any(bmodel)
				dimension(2).volume.dataSpace = this.header.qform.dataSpace;
			end
			D = ni.dataset.Dataset(dimension(1), dimension(2), dat);
		end

		function dat = dataset2nifti (this, D)
			H = this.niftiHeader;
			%H.format = "NIFTI-2";
			H.dataType = D.data.dataType;
			H.numVoxels = D.space.volume.numVoxels;
			H.voxelSize = D.space.volume.voxelSize;
			V = D.space.volume;
			if V.dataSpace == ni.types.DataSpace.Unknown
				% Otherwise, orientation and origin would not be saved
				V.dataSpace = ni.types.DataSpace.Scanner;
			end
			H.qform = V;
			H.sform = V;

			if isTimeSeries(D)
				H.intent = ni.image.IntentType.TIME_SERIES;
				H.numVoxels(4) = D.dim(1);
				H.timeOffset = D.rows.start;
				H.sliceTiming.repetitionTime = D.rows.step;
			elseif isLabel(D)
				H.intent = ni.image.IntentType.LABEL;
				H.numVoxels(4:5) = [1, D.dim(1)];
				this.niftiLabel = unique([D.rows.map.label]);
			else
				H.intent = ni.image.IntentType.NONE;
				H.numVoxels(4:5) = [1, D.dim(1)];
			end
			H.extension(strcmp([H.extension.code], "CIFTI")) = [];
			this.niftiHeader = H;

			dat = zeros(prod(D.space.volume.numVoxels), D.dim(1), D.data.dataType.type);
			dat(D.space.structure.voxelList,:) = value(D.data)';
			assert(isequal(sort(D.space.structure.voxelList), 1:prod(D.space.volume.numVoxels)));
			dat = createFile(this, D, D.dim([2,1]), reshape(dat, H.numVoxels))';
		end

		function dat = dataset2cifti (this, D)
			H = this.niftiHeader;
			H.format = "NIFTI-2";
			H.dataType = D.data.dataType;
			H.numVoxels = [1, 1, 1, 1, D.dim];
			H.qform = ni.space.volume.Volume([1 1 1]);

			if hasBrainModel(D)
				H.qform.dataSpace = D.space.volume.dataSpace;
				if isTimeSeries(D)
					H.intent = ni.image.IntentType.CONNECTIVITY_DENSE_TIME;
				elseif isLabel(D)
					H.intent = ni.image.IntentType.CONNECTIVITY_DENSE_LABELS;
				else
					H.intent = ni.image.IntentType.CONNECTIVITY_DENSE_SCALARS;
				end
			else
				if isTimeSeries(D)
					H.intent = ni.image.IntentType.CONNECTIVITY_PARCELLATED_TIME;
				elseif isLabel(D)
					error('A label by parcel dataset cannot be saved to a CIFTI file.');
				else
					H.intent = ni.image.IntentType.CONNECTIVITY_PARCELLATED_SCALAR;
				end
			end

			H.extension = ni.image.nifti.extensions.CiftiExtension;
			H.extension.dimension = [D.rows, D.space];
			this.niftiHeader = H;

			dat = createFile(this, D, D.dim, reshape(value(D.data), H.numVoxels));
		end

		function dat = createFile (this, D, dim, dat)
			if isa(D.data, 'data.view.PermutedDataView') && isa(D.data.dataSource, 'data.view.ScaledDataView')
				slope = D.data.dataSource.slope;
				intercept = D.data.dataSource.intercept;
				dataType = D.data.dataSource.dataSource.dataType;
			elseif isa(D.data, 'data.view.ScaledDataView')
				slope = D.data.slope;
				intercept = D.data.intercept;
				dataType = D.data.dataSource.dataType;
			else
				slope = 1;
				intercept = 0;
				dataType = D.data.dataType;
			end
			this.niftiHeader.slope = slope;
			this.niftiHeader.intercept = intercept;
			this.niftiHeader.dataType = dataType;

			dat = apply(dataType, (dat - intercept) ./ slope);
			dat = data.buffer(dat); %#ok<PROPLC>
			this.niftiData = scale(dat, slope, intercept);
			dat = scale(dat, slope, intercept, dim, D.data.dataType);
		end

		function readLabels (this)
			this.niftiLabel(:) = [];
			if this.niftiHeader.intent.code == ni.image.IntentType.LABEL
				[p,name] = fileparts(this.file);
				labelFile = this.file;
				try
					labelFile = fullfile(p, this.niftiHeader.auxiliaryFile);
					e = isfile(labelFile);
				catch
					e = false;
				end
				if ~e
					labelFile = fullfile(p, name + ".nii.txt");
					if ~isfile(labelFile)
						labelFile= fullfile(p, name + ".txt");
					end
					if ~isfile(labelFile)
						labelFile= fullfile(p, name + ".tsv");
					end
				end
				if isfile(labelFile)
					this.niftiLabel = ni.types.Label.load(labelFile);
				end
			end
		end

		function saveLabels (this, file)
			if ~isempty(this.niftiLabel) && this.niftiHeader.intent.code == ni.image.IntentType.LABEL
				[p,name] = fileparts(file);
				name = name + ".nii.txt";
				file = fullfile(p, name);
				this.niftiHeader.auxiliaryFile = name;
				save(this.niftiLabel, file);
			end
		end
	end
end
