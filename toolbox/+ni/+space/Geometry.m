classdef (HandleCompatible, Abstract) Geometry < mixin.comparable & matlab.mixin.Heterogeneous
	properties (GetAccess = public, SetAccess = protected)
		numNodes(1,1)	double {mustBeInteger, mustBeNonnegative} = 1
	end

	methods (Access = protected, Static, Sealed)
		function default_object = getDefaultScalarElement
			default_object = ni.space.NullGeometry([0 0 0]);
		end
	end

	methods
		function this = Geometry (numNodes)
			arguments
				numNodes(1,1)	double {mustBeInteger, mustBeNonnegative}
			end

			this.numNodes = double(numNodes);
		end
	end

	methods (Access = public, Sealed)
		function f = isVolume (this)
			f = arrayfun(@(x)isa(x, 'ni.space.volume.Volume'), this);
		end

		function f = isSurface (this)
			f = arrayfun(@(x)isa(x, 'ni.types.Surface'), this);
		end

		function that = join (this)
			arguments
				this(1,:)		ni.space.Geometry
			end

			if isempty(this) || isscalar(this)
				that = this;
				return;
			end

			if isscalar(unique(arrayfun(@class, this, UniformOutput=false)))
				that = joinObjects(this);
				return;
			end
			m = arrayfun(@(x)isa(x, 'ni.space.surface.Mesh') || isa(x, 'ni.reference.surface.Surface'), this);
			f = arrayfun(@(x)isa(x, 'ni.space.surface.Triangulation'), this);
			if all(m)
				that = joinObjects(getSurface(this));
			elseif all(f)
				for i=find(m)
					this(i) = triangulation(this(i));
				end
				that = joinObjects(this);
			elseif all(isSurface(this)) && ~any(m)
				that = ni.types.Surface(sum([this.numNodes]));
			else % Heterogeneous: create a Geometry
				xyz		= cell(size(this));
				edge	= xyz;
				n		= [0, cumsum([this.numNodes])];
				for i=1:length(this)
					xyz{i}	= getLocation(this(i), 1:this(i).numNodes);
					edge{i}	= computeEdges(this(i), 1:this(i).numNodes) + n(i);
				end
				xyz		= cat(1, xyz{:});
				edge	= cat(1, edge{:});
				neigh	= logical(sparse([edge(:,1); edge(:,2)], ...
					[edge(:,2); edge(:,1)], 1, n(end), n(end)));
				that	= ni.space.CustomGeometry(xyz, neigh);
			end
		end

		function dist = distance (this, srcNode, dstNode)
			%distance     Return distances between nodes
			%
			%  D = distance(G, V1, V2) computes the distance along the
			%  minimal path on geometry G from each of the M nodes in vector
			%  V1 to each of the N nodes in vector V2. D will be an M-by-N
			%  matrix of distances.
			%
			%  D = distance(G, V) computes the distance from each of the N
			%  nodes in vector V to all other nodes in V, and returns the
			%  results in a compact format, as a 1-by-(N*(N-1)/2) row vector,
			%  corresponding to the N*(N-1)/2 pairs of nodes in V,
			%  i.e., as the lower left triangle of the full N-by-N distance
			%  matrix in column order. The SQUAREFORM function in the
			%  Statistics Toolbox can be used to convert from and to a
			%  symmetric N-by-N matrix.
			%
			%  The distance between two neighbor nodes is simply the
			%  Euclidean distance between their locations. For nodes that
			%  are not neighbors, however, this is true only if the
			%  geometry is a volume. If the geometry is a triangular mesh,
			%  distances are computed on the surface using the exact
			%  geodesic algorithm. In all other cases, the computation
			%  uses the Dijkstra's algorithm.

			arguments
				this(1,1)		ni.space.Geometry
				srcNode(1,:)	double {mustBeInteger, mustBePositive}
				dstNode(1,:)	double {mustBeInteger, mustBePositive} = []
			end

			n = this.numNodes;
			mustBeLessThanOrEqual(srcNode, n);
			if nargin == 2
				if isempty(srcNode)
					dist = [];
				else
					dist = computeDistanceBetween(this, srcNode);
				end
			else
				mustBeLessThanOrEqual(dstNode, n);
				if isempty(srcNode) || isempty(dstNode)
					dist = zeros(length(srcNode), length(dstNode));
				else
					dist = computeDistance(this, srcNode, dstNode);
				end
			end
		end

		function [varargout] = edges (this, idx)
			%edges               Return list of edges
			%
			%  E = edges(M) returns a X-by-2 matrix containing a list of
			%  the X edges between nodes. Each edge is identified by the
			%  indices of the two nodes sharing that edge.

			arguments
				this(1,:)			ni.space.Geometry
				idx(1,:)			double {mustBeInteger, mustBePositive} = []
			end
			mustBeLessThanOrEqual(idx, min([this.numNodes]));

			varargout = arrayfun(@(x)computeEdges(x, idx), this, 'UniformOutput', false);
		end

		function flag = isEdge (this, edge)
			%isEdge              Test neighbourhood between nodes
			%
			%  F = isEdge(M, V), given an V-by-2 matrix of node indices,
			%  tests whether the two nodes in each row are neighbours,
			%  i.e., whether they share an edge. F will be a V-by-1 array
			%  of logicals containing the results of such a test.

			arguments
				this(1,:)			ni.space.Geometry
				edge(:,2)			double {mustBeInteger, mustBePositive}
			end
			mustBeLessThanOrEqual(edge, min([this.numNodes]));

			flag = arrayfun(@(x)isConnected(x, edge), this, 'UniformOutput', false);
			flag = [flag{:}];
		end

		function [varargout] = neighbors (this, idx)
			%neighbors       Return node neighborhood information
			%
			%  N = neighbors(M, V), given a V-by-1 array of node
			%  indices, returns a V-by-1 cell array containing vectors of
			%  indices of nodes which share edges with (i.e., are
			%  neighbors of) input nodes.

			arguments
				this(1,:)			ni.space.Geometry
				idx(1,:)			double {mustBeInteger, mustBePositive} = []
			end
			mustBeLessThanOrEqual(idx, min([this.numNodes]));

			varargout = cell(1, numel(this));
			for i=1:numel(this)
				E = computeEdges(this(i), idx);
				E = [E; E(:,[2,1])]; %#ok<AGROW>
				[ex,start] = ismember(E(:,1), idx);
				start = start(ex);
				E = E(ex,2);
				varargout{i} = accumarray(start, E, [length(idx),1], @(x){x})';
			end
		end

		function [varargout] = neighborMatrix (this, idx)
			%neighborMatrix       Return node neighborhood matrix
			%
			%  A = neighborMatrix(M), where M is a geometry with N
			%  nodes, returns a sparse N-by-N matrix of logicals, where
			%  N(i,j) is true if the i-th and the j-th nodes are neighbors.

			arguments
				this(1,:)			ni.space.Geometry
				idx(1,:)			double {mustBeInteger, mustBePositive} = []
			end
			mustBeLessThanOrEqual(idx, min([this.numNodes]));

			varargout = arrayfun(@(x)computeNeighborMatrix(x, idx), this, 'UniformOutput', false);
		end

		function [varargout] = neighborDistances (this, idx)
			%neighborDistances       Return distances between neighbor nodes
			%
			%  A = neighborDistances(M), where M is a geometry with N
			%  nodes, returns a sparse N-by-N matrix of Euclidean distances,
			%  where N(i,j) contains the distance between the i-th and the
			%  j-th node if and only if they are neighbors, zero otherwise.

			arguments
				this(1,:)			ni.space.Geometry
				idx(1,:)			double {mustBeInteger, mustBePositive} = []
			end
			mustBeLessThanOrEqual(idx, min([this.numNodes]));

			varargout = cell(size(this));
			for i=1:length(this)
				[E,D] = computeNeighborDistances(this(i), idx);
				if isempty(idx)
					n = this.numNodes;
				else
					n = length(idx);
				end
				varargout{i} = sparse([E(:,1); E(:,2)], [E(:,2); E(:,1)], ...
					[D; D], n, n);
			end
		end

		function [varargout] = numNeighbors (this, idx)
			%numNeighbors    Return number of node neighbors
			%
			%  N = numNeighbors(M) returns a V-by-1 array containing
			%  the number of neighbor nodes of each of the V nodes in
			%  the geometry.

			arguments
				this(1,:)			ni.space.Geometry
				idx(1,:)			double {mustBeInteger, mustBePositive} = []
			end
			mustBeLessThanOrEqual(idx, min([this.numNodes]));

			varargout = cell(1, numel(this));
			for i=1:numel(this)
				E = computeEdges(this(i), idx);
				[ex,E] = ismember(E, idx);
				E = E(ex);
				varargout{i} = accumarray(E(:), 1);
			end
		end

		function [varargout] = neighborhood (this, dim, idx)
			%neighborhood       Return neighborhood of each node
			%
			%  A = neighborhood(M, D), where M is a geometry with N
			%  nodes, returns a sparse N-by-N matrix of logicals, where
			%  A(i,j) is true if the j-th node is in the neighborhood of
			%  degree D of the i-th node. A neighborhood of degree D
			%  includes the node itself and all other nodes which can be
			%  reached in up to D steps. D default to 1 (immediate
			%  neighbors).
			%
			%  A = neighborMatrix(M, D, IDX), where IDX is an array of node
			%  indices, return the portion of the neighbor matrix related
			%  to those nodes.

			arguments
				this(1,:)			ni.space.Geometry
				dim(1,1)			double {mustBeInteger, mustBePositive} = 1
				idx(1,:)			double {mustBeInteger, mustBePositive} = []
			end

			mustBeLessThanOrEqual(idx, min([this.numNodes]));

			varargout = cell(size(this));
			for i=1:length(this)
				immediateNeighbors = computeNeighborMatrix(this(i), idx);
				cumulativeNeighbors = speye(this(i).numNodes, this(i).numNodes, 'logical');
				nextNeighbors = immediateNeighbors;
				for j=1:dim
					cumulativeNeighbors = cumulativeNeighbors | nextNeighbors;
					nextNeighbors = logical(immediateNeighbors * nextNeighbors);
				end
				varargout{i} = cumulativeNeighbors;
			end
		end

		function mm = getLocation (this, idx)
			arguments
				this(1,:)	ni.space.Geometry
				idx(:,1)	double {mustBeInteger, mustBePositive} = []
			end

			if isempty(idx)
				idx = 1:min([this.numNodes]);
			else
				mustBeLessThanOrEqual(idx, min([this.numNodes]));
			end
			mm = NaN(length(idx), 3, length(this));
			for i=1:length(this)
				mm(:,:,i) = computeLocation(this(i), idx);
			end
		end

		function mask = erode (this, mask)
			% ERODE    Erode a binary mask along a geometry

			arguments
				this(1,1)		ni.space.Geometry
				mask			logical
			end
			mask = preprocessDataArray(this, mask);
			mask = reshape(erodeMask(this, mask), size(mask));
			mask = postprocessDataArray(this, mask);
		end

		function mask = dilate (this, mask)
			% DILATE    Dilate a binary mask along a geometry

			arguments
				this(1,1)		ni.space.Geometry
				mask			logical
			end
			mask = preprocessDataArray(this, mask);
			mask = reshape(dilateMask(this, mask), size(mask));
			mask = postprocessDataArray(this, mask);
		end

		function [clu, peak] = clusterize (this, data)
			%CLUSTERIZE      Clusterize data on a geometry
			%
			% CLU = CLUSTERIZE(G, MAP) find connected components (clusters)
			% in data MAP, which is spatially organized along the geometry
			% G. G is a scalar Geometry object. MAP is a numeric array
			% whose number of elements is equal to G.numNodes.
			%
			% CLU will be an array of integers the same size as MAP.
			% The elements of CLU are integer values greater than or equal to 0.
			% The elements labeled 0 mark NaN data values. The elements labeled 1
			% make up one cluster; the elements labeled 2 make up a second cluster;
			% and so on.
			%
			% [CLU, PEAK] = CLUSTERIZE(G, MAP) also returns the indices of
			% peak elements in MAP. If PEAK is requested, clusters
			% will be ordered in terms of decreasing peak height, and peaks
			% will be ordered by cluster number and decreasing height.

			arguments
				this(1,1)		ni.space.Geometry
				data			{mustBeNumericOrLogical, mustBeReal}
			end
			data = preprocessDataArray(this, data);

			% Mask and clusterize
			[data, mask] = maskData(this, data);
			clu = reshape(clusterizeMask(this, mask), size(mask));

			if nargout > 1
				if islogical(data)
					peak = [];
				else
					% Extract peaks
					peak = findAndOrderPeaks(this, data, mask);

					% Sort clusters by peak height
					[~,clu]	= ismember(clu, unique(clu(peak), 'stable'));

					% Sort peaks by cluster and height
					pclu	= double(clu(peak));
					pdat	= -double(data(peak));
					[~,j]	= sortrows([pclu(:), pdat(:)]);
					peak	= peak(j)';
				end
				peak = postprocessIndexArray(this, peak);
			end
			clu = postprocessDataArray(this, clu);
		end

		function peak = peaks (this, data)
			%PEAKS      Find peaks in a map
			%
			% PEAK = PEAKS(G, MAP) finds peak values in the map MAP, which
			% is spatially organized along the geometry G. G is a scalar
			% Geometry object. MAP is a numeric array whose number of elements
			% is equal to G.numNodes.
			%
			% A peak is defined as a voxel of node holding a value greater
			% or equal than all its neighbours. PEAK will be a vector of
			% indices into MAP, corresponding to the locations of the peaks,
			% ordered by decreasing height.

			arguments
				this(1,1)		ni.space.Geometry
				data			{mustBeNumeric, mustBeReal}
			end
			data = preprocessDataArray(this, data);

			[data, mask] = maskData(this, data);
			peak = findAndOrderPeaks(this, data, mask);
			peak = postprocessIndexArray(this, peak);
		end

		function [bas, peak] = watershed (this, data, peak)
			%WATERSHED Watershed transform
			% BAS = WATERSHED(G, MAP, PEAK) computes a label matrix identifying
			% the watershed regions in the map MAP, i.e., the catchment
			% basins in which the map can be clusterized. Note that the operation
			% performed is the reverse of the conventional watershed algorithm, in
			% that it  defines negative catchment basins around each local maximum.
			%
			% G is a scalar Geometry object representing the spatial strucure
			% of the map. MAP is a numeric array whose number of elements
			% is equal to G.numNodes. PEAK is an optional array of peak indices,
			% as returned by the PEAKS method of the Geometry class. Pass
			% PEAKS if you have already extracted peaks from the same
			% geometry and map, in order to speed up computation. If you
			% don't pass peaks, they will be automatically computed.
			%
			% BAS will be an array of integers the same size as MAP.
			% The elements of BAS are integer values greater than or equal to 0.
			% The elements labeled 0 mark points with NaN data. The elements
			% labeled 1 belong to the first catchment basin, the elements labeled
			% 2 belong to the second catchment basin, and so on.
			%
			% [BAS, PEAK] = WATERSHED(...) also returns the indices in MAP of the
			% peak element of each catchment basin.

			arguments
				this(1,1)		ni.space.Geometry
				data			{mustBeNumeric, mustBeReal}
				peak			{mustBeInteger, mustBePositive} = []
			end
			[data, peak] = preprocessDataArray(this, data, peak);

			% Mask data
			[data, mask] = maskData (this, data);

			% Compute peaks
			if isempty(peak)
				peak = findAndOrderPeaks(this, data, mask);
			else
				mustBeLessThanOrEqual(peak, this.numNodes);
			end

			% Watershed transform
			[bas, peak] = computeWatershed(this, data, mask, peak);
			bas = reshape(bas, size(data));
			bas = postprocessDataArray(this, bas);
			peak = postprocessIndexArray(this, peak);
		end

		function b = borders (this, data)
			%BORDER             Identify borders in data matrix
			%
			%  B = BORDERS(G, NAP) determines which elements in the data in
			%  MAP, which is spatially organized along the geometry G, are
			%  on a border. B will be a logical array identifying border
			%  elements.

			arguments
				this(1,1)		ni.space.Geometry
				data			{mustBeNumericOrLogical}
			end
			data = preprocessDataArray(this, data);
			if isnumeric(data) && ~isinteger(data)
				data = ~isnan(data);
			end
			b = computeBorders(this, data);
		end

		function data = smooth (this, data, fwhm, arg)
			%SMOOTH             Smooth data
			%
			%  Y = SMOOTH(G, MAP, FWHM) smooths the data in MAP, which is
			%  spatially organized along the geometry G. G is a scalar Geometry
			%  object. MAP is a numeric array whose number of elements is equal
			%  to G.numNodes.
			%
			%  For volume geometries, SMOOTH applies a 3D Gaussian kernel
			%  with full-width-at-half maximum equal to FWHM millimiters.
			%
			%  For non-volume geometries, smoothing is performed by iterative
			%  averaging for FWHM times between neighbor nodes.
			%
			%  The smoothed data is returned in Y.

			arguments
				this(1,1)		ni.space.Geometry
				data			{mustBeNumeric, mustBeReal}
				fwhm(1,1)		double {mustBeReal, mustBePositive, mustBeFinite}
				arg.precomputedDistances(1,:)	ni.space.surface.GeodesicDistances = ni.space.surface.GeodesicDistances.empty
				arg.scaleByNodeArea(1,1)		logical = true
			end

			data = preprocessMultipleDataArray(this, data);

			[data, mask] = maskData(this, data);
			data = reshape(smoothData(this, data, mask, fwhm, arg), size(data));
			data = postprocessMultipleDataArray(this, data);
		end

		function Y = searchlight (this, X, func, dim, threshold)
			%SEARCHLIGHT      Apply a searchlight to a geometry
			%
			%  Y = searchlight(G, X, FUNC, DIM) moves a searchlight of size
			%  DIM along the geometry G and applies function FUNC to each
			%  neighborhood.
			%
			%  X is a matrix of data with N rows and a number of column
			%  compatible with the geometry G. The function then defines a
			%  moving neighborhood centered in turn on each node of the
			%  geometry and applies the function FUNC to each of such
			%  neighborhoods, setting back the results of the function as
			%  the value of the center node in the output data Y.
			%
			%  FUNC must be a handle to a function which accepts an N-by-P
			%  matrix as an argument, where N is the number of rows in X and
			%  P is the number of nodes in the neighborhood, depending on
			%  its size DIM (see below). FUNC must return a scalar or a
			%  column vector of results, which will constitute the value of
			%  Y for the center node of the neighborhood. Thus, Y will be a
			%  matrix organized along the same geometry G, whose number of
			%  rows depends on the results of function FUNC.
			%
			%  DIM determines the size of the searchlight. A value of 1
			%  (default) only includes the immediate neighbors of the
			%  center node in each neighborhood; a value of 2 also includes
			%  the neighbors' neighbors, and so on.
			%
			%  A further argument can be given to set the minimum number of
			%  nodes which must be included in a neighborhood for it to be
			%  considered valid.

			arguments
				this(1,:)		ni.space.Geometry
				X				{mustBeNumeric, mustBeReal}
				func(1,1)		function_handle
				dim(1,1)		double {mustBeInteger, mustBePositive} = 1
				threshold(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
			end

			assert(size(X,2) == this.numNodes, "Invalid data dimensions.");
			[Y, mask] = maskData(this, X);
			Y = applySearchlight(this, Y, mask, func, dim, threshold);
		end

		function D = dataset (this, rows)
			arguments
				this(1,:)		ni.space.Geometry
				rows(1,1)		{mustBeA(rows, ["ni.types.dimensions.Maps", "ni.types.dimensions.Labels", "ni.types.dimensions.Series"])} = ni.types.dimensions.Maps("Map")
			end

			vol = isVolume(this);
			srf = isSurface(this);
			null = ~vol & ~srf;
			if all(null)
				space = ni.types.dimensions.Parcels;
				space.parcel = ni.types.structures.Parcel(sum([this.numNodes]));
			elseif ~any(null)
				space = ni.types.dimensions.BrainModel;
				volumeCreated = false;
				for i=1:length(this)
					if vol(i) && (~volumeCreated || this(i) == space.volume)
						volumeCreated = true;
						structure = ni.types.structures.VoxelSet;
						if isa(this(i), 'ni.space.volume.Subvolume')
							space.volume = volume(this(i));
							structure.voxelList = this(i).voxelList;
						else
							space.volume = this(i);
							structure.voxelList = 1:this(i).numNodes;
						end
					else
						structure = ni.types.structures.NodeSet(this(i).numNodes);
						structure.brainStructure = this(i).brainStructure;
						structure.nodeList = 1:this(i).numNodes;
						add(structure.surfaceSet, this(i));
					end
					space.structure(end+1) = structure;
				end
			else
				error('Brain models and parcels can not be combined in a dataset.');
			end

			D = ni.dataset.Dataset(rows, space);
		end
	end

	methods (Access = private)
		function [data, mask] = maskData (~, data)
			if islogical(data)
				mask = data;
				data = double(data);
			else
				if isinteger(data)
					mask = data > 0;
					data = double(data);
				else
					mask = ~isnan(data);
				end
				data(~mask) = -Inf;
			end
			mask = all(mask, [1, 3:ndims(mask)]);
		end

		function peak = findAndOrderPeaks (this, data, mask)
			% Find peaks
			peak	= findPeaks(this, data, mask);

			% Sort peaks from higher to lower
			peak	= find(peak);
			[~,j]	= sort(-data(peak));
			peak	= peak(j);
		end
	end

	methods (Access = protected, Sealed)
		function [b,c] = uniqueObjects (this, varargin) %#ok<VANUS>
			[~,b,c] = unique(getComparable(this), 'rows', 'stable');
		end

		function e = compareObjects (this, that)
			e = all(getComparable(this) == getComparable(that), 2);
		end
	end

	methods (Access = protected)
		function x = getComparable (this)
			x = [this.numNodes]';
		end

		function that = joinObjects (this)
			that = ni.space.CompositeGeometry(this);
		end

		function mm = computeLocation (this, idx)
			mm = NaN(length(idx), 3, numel(this));
		end

		function dist = computeDistanceBetween (~, node)
			n = length(node);
			dist = NaN(1, n*(n-1)/2);
		end

		function dist = computeDistance(~, srcNode, dstNode)
			dist = NaN(length(srcNode), length(dstNode));
		end

		function [E, D] = computeNeighborDistances (this, idx)
			if isempty(idx)
				E = computeEdges(this, 1:this.numNodes);
				xyz = computeLocation(this, 1:this.numNodes);
			else
				E = computeEdges(this, idx);
				[~,E] = ismember(E, idx);
				E = E(all(E>0,2),:);
				xyz = computeLocation(this, idx);
			end
			D = sqrt(sum((xyz(E(:,1),:) - xyz(E(:,2),:)).^2, 2));
		end

		function edge = computeEdges (~, ~)
			edge = zeros(0,2);
		end

		function flag = isConnected (~, edge)
			flag = false(size(edge,1),1);
		end

		function neigh = computeNeighborMatrix (this, idx)
			n = length(idx);
			if n == 0
				n = this.numNodes;
			end
			neigh = logical(sparse([], [], [], n, n));
		end

		function mask = erodeMask (this, mask)
			mask = erodeByNeighbors(this, mask);
		end

		function mask = dilateMask (this, mask)
			mask = dilateByNeighbors(this, mask);
		end

		function clu = clusterizeMask (this, mask)
			clu = clusterizeByNeighbors(this, mask);
		end

		function peak = findPeaks (this, data, mask)
			peak = peaksByNeighbors(this, data, mask);
		end

		function [bas, peak] = computeWatershed (this, data, mask, peak)
			[bas, peak] = watershedByNeighbors(this, data, mask, peak);
		end

		function b = computeBorders (this, data)
			E = computeEdges(this, []);
			d = data(E);
			d = ~all(isnan(d), 2) & d(:,1) ~= d(:,2);
			b = false(size(data));
			b(E(d,1)) = true;
		end

		function y = smoothData (this, data, mask, niters, ~)
			y = smoothByIterativeAveraging(this, data, mask, niters);
		end

		function data = applySearchlight(this, data, mask, func, dim, threshold)
			data = applySeachlightByNeighbors(this, data, mask, func, dim, threshold);
		end

		function data = preprocessMultipleDataArray (this, data)
			assert(ismatrix(data), "Invalid data dimensions.");
			assert(size(data,2) == this.numNodes, "Invalid data dimensions.");
		end

		function [data, peak] = preprocessDataArray (this, data, peak)
			assert(numel(data) == this.numNodes, "Invalid data dimensions.");
			if nargin < 3 || isempty(peak)
				peak = [];
			else
				mustBeLessThanOrEqual(peak, this.numNodes);
			end
		end

		function data = postprocessMultipleDataArray (~, data)
		end

		function data = postprocessDataArray (~, data)
		end

		function index = postprocessIndexArray (~, index)
		end
	end

	methods (Access = protected, Sealed)
		function mask = erodeByNeighbors (this, mask)
			neigh = computeNeighborMatrix(this, 1:this.numNodes);
			mask(any(neigh(:,~mask),2)) = false;
		end

		function mask = dilateByNeighbors (this, mask)
			neigh = computeNeighborMatrix(this, 1:this.numNodes);
			mask(any(neigh(:,mask),2)) = true;
		end

		function clu = clusterizeByNeighbors (this, mask)
			neigh		= computeNeighborMatrix(this, 1:this.numNodes);
			clu			= uint32(mask);
			clu(mask)	= conncomp(graph(neigh(mask,mask)));
		end

		function mask = peaksByNeighbors (this, data, mask)
			n		= sum(mask);
			neigh	= computeNeighborMatrix(this, find(mask));
			data	= data(mask);
			peak	= -ones(1,n);

			% Cycle over all peaks
			for j=1:n
				if peak(j) == -1
					d = data(j) - data(neigh(:,j));
					if all(d > 0)		% Assign peaks a value of -2
						peak(j) = -2;
						peak(neigh(:,j)) = 0;
					elseif any(d < 0)	% Assign non-peaks a value of 0
						peak(j) = 0;
					else				% Assign members of a plateau a positive number
						peak(j) = sum(d==0);
					end
				end
			end

			% Unveil plateaus
			for i=1:max(peak)
				for j=find(peak > 0)
					if sum(data(neigh(:,j)) > 0) == peak(j)
						peak(j) = -2;
					else
						peak(j) = 0;
					end
				end
			end

			mask(mask) = peak ~= 0;
		end

		function [basin, peak] = watershedByNeighbors (this, data, mask, peak)
			% Get map, mask, and neighbor information
			data			= data(:);
			mask			= mask(:);
			n				= sum(mask);
			data			= data(mask);
			maskIdx			= find(mask);
			[ex, peak]		= ismember(peak, maskIdx);
			peak			= peak(ex);
			neigh			= computeNeighborMatrix(this, maskIdx);

			basin			= zeros(size(mask), 'uint32');
			if isempty(peak)
				return;
			end

			% Compute the peak map
			bas				= zeros(1,n);
			bas(peak)		= 1:length(peak);
			assignedVal		= -Inf(n,1);
			lastAdded		= bas > 0;
			while any(lastAdded)
				assignedVal(lastAdded) = data(lastAdded);

				% Identify nodes close to those added last time but not
				% marked yet, and within the mask
				toBeAdded	= full(any(neigh(:,lastAdded),2)) & isinf(assignedVal);

				% For new nodes, get the maximum neighbour value and its
				% index
				[v,m]		= arrayfun(@maxNeighbor, find(toBeAdded));

				% Add only nodes with values less than neighbours
				mustAdd					= v >= data(toBeAdded);
				toBeAdded(toBeAdded)	= mustAdd;

				% Save nodes and prepare next cycle
				bas(toBeAdded)	= bas(m(mustAdd));
				lastAdded		= toBeAdded;
			end

			% Determine which edges are at the border between two basins
			[i,j] = find(neigh);
			edge = reshape([i,j], [], 2); % also when there is a single node
			onBorder = all(bas(edge) > 0, 2) & diff(bas(edge), 1, 2);
			edge = edge(onBorder,:);

			% Exclude the node with the lower value for each border
			[~,idx] = min(data(edge), [], 2);
			bas(edge(idx==1,1)) = 0;
			bas(edge(idx==2,2)) = 0;

			% Filter extra peaks
			[~, idx] = unique(bas(peak), 'first');
			peak = peak(idx);

			% Return to unmasked space
			basin = zeros(size(mask), 'uint32');
			basin(mask) = bas;
			peak = maskIdx(peak);

			function [v,m] = maxNeighbor (j)
				v = assignedVal;
				v(~neigh(:,j)) = -Inf;
				[v,m] = max(v);
			end
		end

		function data = fwhmSmoothingHagler (this, data, mask, fwhm)
			% Get map, mask, and neighbor information
			n		= sum(mask(:));
			maskIdx = find(mask);
			neigh	= computeNeighborMatrix(this, maskIdx);
			xyz		= computeLocation(this, maskIdx);
			[i,j]	= find(tril(neigh));
			dist	= mean(sqrt(sum((xyz(i,:) - xyz(j,:)).^2)));

			% Graph Laplacian (see spm_mesh_smooth.m in SPM12)
			GL		= speye(n,n) + (double(neigh) - spdiags(sum(neigh,2),0,n,n))/16;

			% Iterative smoothing
			for i=1:size(data,1)
				val = data(i, mask)';
				rfwhm	= 0;
				while rfwhm < fwhm
					val		= GL * val;
					rfwhm	= dist * sqrt(-2 * log(2) / log(1 - var(data(i) - data(j)) / (2*var(val))));
				end
				data(i, mask) = val';
			end
		end

		function data = smoothByIterativeAveraging (this, data, mask, niters)
			% Compute number of iterations from FWHM
			%
			% FreeSurfer algorithm
			% avgarea = sum(faceArea(this)) ./ this.numNodes;
			% gstd    = fwhm / sqrt(log(256.0));
			% niters  = floor(1.14*(4*pi*(gstd.^2))/(7*avgarea) + 0.5);
			%
			% SurfStat/SPM algorithm
			% niters  = ceil(fwhm^2/(2*log(2)));

			% Get map, mask, and neighbor information
			n		= sum(mask(:));
			neigh	= computeNeighborMatrix(this, find(mask));

			% Graph Laplacian (see spm_mesh_smooth.m in SPM12)
			GL		= speye(n,n) + (double(neigh) - spdiags(sum(neigh,2),0,n,n))/16;

			% Iterative smoothing
			for i=1:size(data,1)
				val = data(i, mask)';
				for n=1:niters
					val	= GL * val;
				end
				data(i,mask) = val';
			end
		end

		function results = applySeachlightByNeighbors (this, data, mask, func, dim, threshold)
			data	= data(:,mask,:);
			n		= size(data,2);
			neigh	= computeNeighborMatrix(this, find(mask));
			cached	= nargout(func) > 1;

			if cached
				cache = cell(1,n);
				done = false(1,n);
				queue = [];
				tmpResults = callCachedFunction(1, true);
			else
				tmpResults = callUncachedFunction(1, true);
			end

			assert(iscolumn(tmpResults), 'The result of the searchlight operation must be a column vector.');
			maskedResults = NaN(size(tmpResults,1), size(data,2));
			maskedResults(:,1) = tmpResults;
			clear tmpResults

			if cached
				processQueue();
				while ~all(done)
					queue = find(~done, 1);
					processQueue();
				end
			else
				for i=2:n
					maskedResults(:,i) = callUncachedFunction(i, false);
				end
			end

			results = NaN(size(maskedResults,1), length(mask));
			results(:,mask) = maskedResults;

			function results = callUncachedFunction (index, force)
				ne = getNeighborhood(index);
				if force
					results = func(data(:, ne, :));
					if length(ne) < threshold
						results(:) = NaN;
					end
				elseif length(ne) >= threshold
					results = func(data(:, ne, :));
				else
					results = NaN;
				end
			end

			function processQueue
				while ~isempty(queue)
					if queue(1) < 0
						cache{-queue(1)} = [];
						log.info('Searchlight: %3.0f%%...\n', sum(done)/length(done)*100);
					else
						maskedResults(:,queue(1)) = callCachedFunction(queue(1), false);
					end
					queue(1) = [];
				end
			end

			function results = callCachedFunction (index, force)
				ne = getNeighborhood(index);
				if force
					[results, cache(ne)] = func(data(:, ne, :), cache(ne));
					if length(ne) < threshold
						results(:) = NaN;
					end
				elseif length(ne) >= threshold
					[results, cache(ne)] = func(data(:, ne, :), cache(ne));
				else
					results = NaN;
				end
				done(index) = true;
				queue = [queue; ne(~done(ne)); -index];
			end

			function ne = getNeighborhood (index)
				ne = neigh(:,index);
				for d=2:dim
					ne(any(neigh(:,ne),2)) = true;
				end
				ne(index) = false;
				ne = [index; find(ne)];
			end
		end
	end
end
