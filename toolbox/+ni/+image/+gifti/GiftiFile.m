classdef GiftiFile < ni.image.ImageFile
	properties (Access = public, Dependent, AbortSet)
		metadata(1,1)		ni.types.Metadata
		label(1,:)			ni.types.Label
	end
	
	properties (Access = public, Dependent)
		matrix(1,:)			ni.image.gifti.GiftiMatrix
	end
	
	properties (Access = private)
		giftiMetadata(1,1)	ni.types.Metadata
		giftiLabel(1,:)		ni.types.Label
		giftiMatrix(1,:)	ni.image.gifti.GiftiMatrix
	end
	
	methods
		function this = GiftiFile (varargin)
			this = this@ni.image.ImageFile("GIFTI", varargin{:});
		end
		
		function metadata = get.metadata (this)
			load(this); %#ok<LOAD>
			metadata = this.giftiMetadata;
		end
		
		function set.metadata (this, metadata)
			this.giftiMetadata = metadata;
		end
		
		function label = get.label (this)
			load(this); %#ok<LOAD>
			label = this.giftiLabel;
		end
		
		function set.label (this, label)
			this.giftiLabel = label;
		end
		
		function matrix = get.matrix (this)
			load(this); %#ok<LOAD>
			matrix = this.giftiMatrix;
		end
		
		function set.matrix (this, matrix)
			this.giftiMatrix = matrix;
		end
	end
	
	methods (Access = protected)
		function processConstructorArg (this, index, arg)
			try
				this.giftiMatrix = arg;
			catch
				processConstructorArg@ni.image.ImageFile(this, index, arg);
			end
		end
		
		function onLoad (this, reader)
			xml = io.serialization.XmlDecoder.decode(readChar(reader));
			if xml.Name ~= "GIFTI"
				error('ni:gifti:notgifti', 'Not a GIFTI 1.0 file.');
			end
			if ~any(getAttribute(xml, "Version", DataType="string") == ["1","1.0"])
				error('ni:gifti:missingattr', 'Unknown specification version of GIFTI file.');
			end
			n = getAttribute(xml, "NumberOfDataArrays", DataType="number");
			if ismissing(n)
				error('ni:gifti:missingattr', 'Missing mandatory attributes for GIFTI root element.');
			end
			
			% Read children elements
			this.giftiMetadata	= ni.types.Metadata.decode(xml);
			this.giftiLabel		= ni.types.Label.decode(xml);
			this.giftiMatrix	= ni.image.gifti.GiftiMatrix.decode(xml, reader.name);
			if length(this.giftiMatrix) ~= n
				error('ni:gifti:numdataarrays', 'Mismatch between expected and effective number of data array.');
			end
			onLoad@ni.image.ImageFile(this, reader);
		end
		
		function onSave (this, dest)
			S.Version_XmlAttribute = "1.0";
			S.NumberOfDataArrays_XmlAttribute = length(this.giftiMatrix);
			[name, val] = encode(this.giftiMetadata);
			if ~isempty(val)
				S.(name) = val;
			end
			[name, val] = encode(this.giftiLabel);
			S.(name) = val;
			[name, val] = encode(this.giftiMatrix);
			S.(name) = val;
			xmlencode(S, dest, RootName="GIFTI");
		end
		
		function onFlush (this)
			flush(this.matrix);
		end
		
		function type = onImageTypes (this)
			types = getDataTypes(this);
			type = types.type;
			if ~isempty(types.pointSet)
				type(end+1) = ni.image.ImageType.Pointset;
			end
			if ~isempty(types.triangle)
				type(end+1) = ni.image.ImageType.Triangulation;
			end
			if ~isempty(types.pointSet) && ~isempty(types.triangle)
				type(end+1) = ni.image.ImageType.Surface;
			end
			if ~isempty(types.data)
				type(end+1) = ni.image.ImageType.SurfaceData;
			end
		end
		
		function D = onLoadDataset (this, surfaceSet)
			D = ni.dataset.Dataset.empty;
			types = arrayfun(@getDataTypes, this);
			hasData = arrayfun(@(x)~isempty(x.data), types);
			if ~any(hasData)
				return;
			end

			add(surfaceSet, getMeshes(this, types, surfaceSet.surface));
			for i=find(hasData)
				D = [D, assembleDataset(this(i), types(i), surfaceSet.surface)]; %#ok<AGROW>
			end
		end
		
		function dat = onSaveDataset (this, dataset)
			this.giftiMetadata = ni.types.Metadata;
			this.giftiMetadata.AnatomicalStructurePrimary = string(dataset.space.structure(1).brainStructure);
			this.giftiLabel(:) = [];
			if isTimeSeries(dataset)
				intent = ni.image.IntentType.TIME_SERIES;
				this.giftiMetadata.TimeStep = dataset.rows.step;
			elseif isLabel(dataset)
				intent = ni.image.IntentType.LABEL;
				this.giftiLabel = [dataset.rows.map.label];
			elseif ~isempty(this.file) && endsWith(this.file, ".shape.gii")
				intent = ni.image.IntentType.SHAPE;
			else
				intent = ni.image.IntentType.NORMAL;
			end
			
			mat = ni.image.gifti.GiftiMatrix.empty;
			index = indices(dataset, 'Collapse', false);
			isMap = ~isTimeSeries(dataset);
			for i=find(isSurface(dataset.space.structure))
				if dataset.space.structure(i).dim == dataset.space.structure(i).numNodes
					dat = dataset.data(:,index{i})';
				else
					if isinteger(dataset.data)
						dat = zeros(dataset.space.structure(i).numNodes, dataset.dim(1));
					else
						dat = NaN(dataset.space.structure(i).numNodes, dataset.dim(1));
					end
					dat(dataset.space.structure(i).nodeList,:) = dataset.data(:,index{i})';
				end
				for j=1:dataset.dim(1)
					mat(end+1) = ni.image.gifti.GiftiMatrix(dat(:,j)); %#ok<AGROW>
					mat(end).header.intent = intent;
					if isMap
						mat(end).header.metadata.Name = dataset.rows.map(j).name;
					end
				end
			end
			this.giftiMatrix = mat;
			dat = dataset.data;
		end
		
		function mesh = onLoadSurface (this, surfaceSet)
			types = arrayfun(@getDataTypes, this);
			mesh = getMeshes(this, types, surfaceSet.surface);
		end
		
		function onSaveSurface (this, S)
			mat1 = ni.image.gifti.GiftiMatrix(single(S.node));
			mat1.header.intent = ni.image.IntentType.POINTSET;
			mat1.header.transform = ni.space.volume.AffineTransform;
			mat1.header.transform.finalDataSpace = S.dataSpace;
			mat1.header.metadata.brainStructure = S.brainStructure;
			mat1.header.metadata.geometricType = S.geometricType;

			mat2 = ni.image.gifti.GiftiMatrix(int32(S.triangle));
			mat2.header.intent = ni.image.IntentType.TRIANGLE;
			mat2.header.metadata.topologicalType = S.topologicalType;

			this.giftiMatrix = [mat1, mat2];
		end
	end
	
	methods (Access = private)
		function types = getDataTypes (this)
			% Identify the type, hemisphere and surface ID of each array
			dataArray	= [this.matrix];
			H			= [dataArray.header];
			intent		= [H.intent];
			intent		= [intent.code];
			
			nodeIndex	= extractNodeIndex(intent, dataArray);
			numNodes	= length(nodeIndex);
			triangle	= extractTriangle(intent, dataArray);
			pointset	= extractPointsets(intent, dataArray, numNodes);
			[dataArray, type] = extractData(intent, dataArray, numNodes);

			types = struct( ...
				'nodeIndex', nodeIndex, ...
				'pointSet', pointset, ...
				'triangle', triangle, ...
				'data', dataArray, ...
				'type', type);
		end
		
		function S = getMeshes (this, types, mesh)
			hasPointSet = arrayfun(@(x)~isempty(x.pointSet), types);
			hasTriangle = arrayfun(@(x)~isempty(x.triangle), types);
			hasSurface = hasPointSet & hasTriangle;
			
			S = ni.space.surface.Mesh.empty;
			for i=find(hasSurface)
				for j=1:length(types(i).pointSet)
					S = [S, assembleSurface(this(i), types(i).pointSet(j), types(i).triangle)]; %#ok<AGROW>
				end
			end
			this(hasSurface)		= [];
			types(hasSurface)		= [];
			hasPointSet(hasSurface) = [];
			
			triangle = [types.triangle];
			topoNumNodes = arrayfun(@(x)max(x.triangle(:)), triangle);
			for i=find(hasPointSet)
				for j=1:length(types(i).pointSet)
					idx = find(types(i).pointSet(j).numNodes == topoNumNodes, 1);
					if isempty(idx) && ~isempty(mesh)
						idx = find(types(i).pointSet(j).numNodes == [mesh.numNodes], 1);
						if ~isempty(idx)
							mesh = getSurface(mesh(idx));
							S = [S, assembleSurface(this(i), types(i).pointSet(j), mesh(idx).triangle)]; %#ok<AGROW>
						end
					else
						S = [S, assembleSurface(this(i), types(i).pointSet(j), triangle(idx))]; %#ok<AGROW>
					end
				end
			end
		end
		
		function mesh = assembleSurface (this, pointSet, triangle)
			if isempty(triangle)
				triangle = standardTopology(ni.space.surface.MeshDensity.get(pointSet.numNodes), pointSet.brainStructure);
				if isempty(triangle)
					mesh = ni.space.surface.Mesh.empty;
					return;
				end
			end
			
			mesh = ni.space.surface.Mesh(double(pointSet.node(:,:)), triangle.triangle(:,:));
			mesh.topologicalType = triangle.topologicalType;
			mesh.brainStructure = pointSet.brainStructure;
			mesh.dataSpace = pointSet.dataSpace;
			mesh.geometricType = pointSet.geometricType;
			mesh.source = this;
		end
		
		function D = assembleDataset (this, types, mesh)
			switch types.type
				case ni.image.ImageType.Map
					rows = ni.types.dimensions.Maps;
					rows.map = ni.types.Map(getNames(types.data));
				case ni.image.ImageType.TimeSeries
					rows = ni.types.dimensions.Series;
					if isscalar(types.data)
						rows.numPoints = types.data.data.dim(2);
					else
						rows.numPoints = length(types.data);
					end
					if isfield(this.giftiMetadata, 'TimeStep')
						rows.step = this.giftiMetadata.TimeStep;
					end
				case ni.image.ImageType.Labels
					rows = ni.types.dimensions.Labels;
					rows.map = ni.types.LabelMap(getNames(types.data));
					[rows.map.label] = deal(this.label);
			end
			
			numNodes = types.data(1).data.dim(1);
			
			space = ni.types.dimensions.BrainModel;
			space.structure = ni.types.structures.NodeSet(numNodes);
			if isfield(this.metadata, 'AnatomicalStructurePrimary')
				space.structure.brainStructure = this.metadata.AnatomicalStructurePrimary;
			elseif isfield(types.data(1).header.metadata, 'AnatomicalStructurePrimary')
				space.structure.brainStructure = types.data(1).header.metadata.AnatomicalStructurePrimary;
			end

			if space.structure.brainStructure == ni.types.BrainStructure.Unknown
				if isempty(types.nodeIndex)
					mesh = mesh([mesh.numNodes] == numNodes);
					if isempty(mesh)
						mesh = standardTopology(ni.space.surface.MeshDensity.get(numNodes));
					end
				else
					mesh = mesh([mesh.numNodes] >= max(types.nodeIndex));
					[~,j] = min([mesh.numNodes]);
					mesh = mesh(j);
				end
				if ~isempty(mesh)
					space.structure.brainStructure = mesh(1).brainStructure;
				end
			end
			
			if isempty(types.nodeIndex)
				space.structure.nodeList = 1:numNodes;
			else
				space.structure.nodeList = types.nodeIndex;
			end
			D = ni.dataset.Dataset(rows, space, cat(2, types.data.data)');
			D.source = this;
		end
	end
end

function names = getNames (matrix)
	names = arrayfun(@getName, matrix);
end

function name = getName (matrix)
	if isfield(matrix.header.metadata, 'Name')
		name = string(matrix.header.metadata.Name);
	else
		name = "";
	end
end

function nodeIndex = extractNodeIndex (intent, matrix)
	isSparse = intent == ni.image.IntentType.NODE_INDEX;
	if any(isSparse(2:end))
		warning('A NODE_INDEX matrix must be the first matrix in a GIFTI file.');
		nodeIndex = [];
		return;
	end
	isSparse = isSparse(1);
	if isSparse
		nodeIndex = matrix(1).data(:);
	else
		nodeIndex = [];
	end
end

function triangle = extractTriangle (intent, matrix)
	idx = intent == ni.image.IntentType.TRIANGLE;
	if sum(idx) > 1
		error('Multiple triangulations in the same GIFTI file are not supported.');
	end
	matrix = matrix(idx);
	if isempty(matrix)
		triangle = struct('triangle', {}, 'numTriangles', {}, 'topologicalType', {});
	else
		triangle.triangle = matrix.data;
		triangle.numTriangles = size(triangle.triangle,1);
		if isfield(matrix.header.metadata, 'topologicalType')
			triangle.topologicalType = matrix.header.metadata.topologicalType;
		else
			triangle.topologicalType = ni.space.surface.TopologicalType.Unknown;
		end
	end
end

function pointSet = extractPointsets (intent, matrix, predefinedNumNodes)
	idx = intent == ni.image.IntentType.POINTSET;
	matrix = matrix(idx);
	if isempty(matrix)
		pointSet = struct([]);
	else
		[numNodes,~,j] = unique(arrayfun(@(x)x.data.dim(1), matrix));
		if length(numNodes) > 1
			warning('All pointset arrays in a GIFTI file should have the same number of nodes.');
			k = find(numNodes == predefinedNumNodes);
			if isempty(k)
				[~,k] = max(numNodes);
			end
			numNodes = numNodes(k);
			matrix = matrix(j==k);
		end
		if predefinedNumNodes ~= 0
			if predefinedNumNodes ~= numNodes
				error('Wrong number of nodes in data array (%d): must be %d.', numNodes, predefinedNumNodes);
			end
		end
		pointSet = struct('node', {matrix.data});
		for i=1:length(matrix)
			pointSet(i).numNodes = size(pointSet(i).node, 1);
			if isfield(matrix(i).header.metadata, 'brainStructure')
				pointSet(i).brainStructure = matrix(i).header.metadata.brainStructure;
			else
				pointSet(i).brainStructure = ni.types.BrainStructure.Cortex;
			end
			if isfield(matrix(i).header.metadata, 'geometricType')
				pointSet(i).geometricType = matrix(i).header.metadata.geometricType;
			else
				pointSet(i).geometricType = ni.space.surface.GeometricType.Unknown;
			end
			if ~isempty(matrix(i).header.transform)
				pointSet(i).dataSpace = matrix(i).header.transform(end).finalDataSpace;
			else
				pointSet(i).dataSpace = ni.types.DataSpace.Unknown;
			end
		end
	end
end

function [matrix, type] = extractData (intent, matrix, predefinedNumNodes)
	map			= [intent.code] < ni.image.IntentType.LABEL.code | intent == ni.image.IntentType.SHAPE;
	label		= intent == ni.image.IntentType.LABEL | intent == ni.image.IntentType.NEURONAME;
	timeSeries	= intent == ni.image.IntentType.TIME_SERIES;
	if any(map) + any(label) + any(timeSeries) > 1
		error('A GIFTI file may not contain a combination of maps, labels, and time series.');
	end
	if any(map)
		type = ni.image.ImageType.Map;
		matrix = matrix(map);
	elseif any(label)
		type = ni.image.ImageType.Labels;
		matrix = matrix(label);
	elseif any(timeSeries)
		type = ni.image.ImageType.TimeSeries;
		matrix = matrix(timeSeries);
	else
		type = ni.image.ImageType.empty;
		matrix = [];
		return;
	end
	
	numNodes = arrayfun(@(x)x.data.dim(1), matrix);
	if length(unique(numNodes)) > 1
		error('All data arrays in a GIFTI file must have the same number of nodes.');
	end
	if predefinedNumNodes ~= 0
		if predefinedNumNodes ~= numNodes(1)
			error('Wrong number of nodes in data array (%d): must be %d.', numNodes(1), predefinedNumNodes);
		end
	end
	ndims = arrayfun(@(x)length(x.data.dim), matrix);
	dims = arrayfun(@(x)x.data.dim(2), matrix);
	if any(ndims ~= 2)
		error('Data arrays must have a N-by-1 size, where N is the number of nodes.');
	end
	if type == ni.image.ImageType.TimeSeries && isscalar(dims)
		return;
	end
	if ~all(dims == 1)
		error('Data arrays must have a N-by-1 size, where N is the number of nodes.');
	end
end
