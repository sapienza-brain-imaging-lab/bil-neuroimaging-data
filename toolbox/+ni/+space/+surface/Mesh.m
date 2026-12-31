classdef (ConstructOnLoad = false) Mesh < ni.space.surface.Triangulation & matlab.mixin.Copyable
	%MESH             A 3D surface mesh
	%
	%  this = ni.space.surface.Mesh(P, TRI) creates a 3D mesh from the
	%  triangulation connectivity matrix TRI and the points P.
	%
	%  TRI is an m-by-3 matrix where m is the number of triangles.  Each
	%  row of TRI is a triangle defined by node IDs - the row numbers of
	%  the points P.
	%
	%  P is a n-by-3 matrix of node locations, where n is the number of
	%  nodes in the mesh.

	properties (Access = public, Dependent)
		node(:,3)				double {mustBeReal}
	end

	properties (Access = public)
		dataSpace(1,1)			ni.types.DataSpace = ni.types.DataSpace.Unknown
	end

	properties (GetAccess = public, SetAccess = {?ni.space.surface.Mesh, ?ni.image.ImageFile}, Transient)
		source			= ni.image.ImageFile.empty
	end

	properties (Access = private, Transient)
		geodesicHelper
		precomputedDistanceMatrix	ni.space.surface.GeodesicDistances
	end

	methods
		function this = Mesh (nodes, triangles)
			arguments
				nodes(:,3)		double {mustBeReal}
				triangles(:,3)	double {mustBeInteger, mustBePositive}
			end

			this = this@ni.space.surface.Triangulation(nodes, triangles);
		end

		function v = get.node (this)
			v = this.tri.Points;
		end

		function set.node (this, v)
			mustBeSized(v, size(this.tri.Points));
			setTriangulation(this, v, this.tri.ConnectivityList);
		end
	end

	methods (Access = public, Sealed)
		function T = triangulation (this)
			for i=1:numel(this)
				T(i) = ni.space.surface.Triangulation(this(i).tri.Points, this(i).tri.ConnectivityList); %#ok<AGROW>
			end
			[T.brainStructure]	= deal(this(i).brainStructure);
			[T.topologicalType] = deal(this(i).topologicalType);
		end

		function this = save (this, fileName)
			arguments
				this(1,1)		ni.space.surface.Mesh
				fileName(1,1)	string = string(missing)
			end

			if ismissing(fileName)
				if isempty(this.source)
					error("This mesh has no associated source. Specify a file name to save to.");
				end
			else
				this = createFile(this, fileName);
			end
			save(this.source);
		end

		function this = createFile (this, fileName)
			arguments
				this(1,:)		ni.space.surface.Mesh
				fileName(1,1)	string = string(missing)
			end

			miss = ismissing(fileName) || fileName == "";
			if miss
				fileName = "surface.gii";
			end
			for i=1:length(this)
				if isempty(this(i).source) || ~miss
					[~,~,e] = fileparts(fileName);
					if e == ".gii"
						this(i).source = ni.image.gifti.GiftiFile(fileName, this(i));
					else
						error("Cannot save a dataset to a file with '%s' extension: unknown format.", extractAfter(e,1));
					end
				end
			end
		end

		function this = extract (this, nodeidx, xyz)
			%extract        Extract a subset of the mesh
			%  this = extract(this, IDX, XYZ) creates a new mesh containing
			%  only the nodes of this included in the index vector IDX, and
			%  assign these nodes the locations in the (optional) n-by-3
			%  matrix XYZ, where n is the length of IDX.

			this = extract@ni.space.surface.Triangulation(this, nodeidx);
			if nargin > 2
				this.node = xyz;
			end
		end

		function flag = isFiducial (this)
			flag = ismember([this.geometricType], [ ...
				ni.space.surface.GeometricType.MidThickness, ...
				ni.space.surface.GeometricType.White, ...
				ni.space.surface.GeometricType.Pial ...
				]);
		end

		function [varargout] = faceNormals (this, varargin)
			%faceNormals        Return normalized triangle normals
			%
			%  N = faceNormals(this) returns a F-by-3 matrix of normalized
			%  triangle normals, where F is the number of triangles in the mesh.
			%
			%  N = faceNormals(this, SI) returns normalized triangle normals of
			%  triangles indexed by vector SI.

			if isscalar(this)
				varargout{1} = faceNormal(this.tri, varargin{:});
			else
				varargout = cellfun(@(x)faceNormal(x, varargin{:}), {this.tri}, 'UniformOutput', false);
			end
		end

		function [varargout] = nodeNormals (this, varargin)
			%nodeNormals      Return normalized node normals
			%
			%  N = nodeNormals(this) returns a V-by-3 matrix of normalized
			%  node normals, where V is the number of nodes in the mesh.
			%
			%  N = nodeNormals(this, SI) returns normalized node normals of
			%  nodes indexed by vector SI.

			if isscalar(this)
				varargout{1} = vertexNormal(this.tri, varargin{:});
			else
				varargout = cellfun(@(x)vertexNormal(x, varargin{:}), {this.tri}, 'UniformOutput', false);
			end
		end

		function [varargout] = nodeCurvature (this, varargin)
			%nodeCurvature         Compute a crude approximation of the curvature of a mesh
			%
			%  C = nodeCurvature(this) returns a N-by-1 matrix containing
			%  the curvature at each of the N nodes in the mesh.
			%
			%  C = nodeCurvature(this, SI) returns the curvature at nodes
			%  indexed by vector SI.
			%
			%  Code taken from SPM_MESH_CURVATURE
			%  Copyright (C) 2008 Wellcome Trust Centre for Neuroimaging

			if isscalar(this)
				N = this.numNodes;
				A = this.neighborMatrix;
				A = sparse(1:N, 1:N, 1./sum(A,2)) * A;
				C = (A-speye(size(A))) * this.tri.Points;
				N = -this.nodeNormals;
				C = sign(sum(N.*C,2)) .* sqrt(sum(C.*C,2));
				if nargin > 1
					C = C(varargin{1});
				end
				varargout{1} = C;
			else
				varargout = arrayfun(@(x)nodeCurvature(x,varargin{:}), this, 'UniformOutput', false);
			end
		end

		function [varargout] = triangleCenter (this, varargin)
			%triangleCenter         Return center of each triangle
			%
			%  A = triangleCenter(this) returns a F-by-3 matrix containing the
			%  coordinates of the centres of the F triangular triangles in the mesh.
			%
			%  N = triangleCenter(this, SI) returns the centres of the triangles
			%  indexed by vector SI.

			if isscalar(this)
				if nargin < 2
					varargout{1} = incenters(this.tri, 1:this.numTriangles);
				else
					varargout{1} = incenters(this.tri, varargin{1});
				end
			else
				varargout = arrayfun(@(x)triangleCenter(x,varargin{:}), this, 'UniformOutput', false);
			end
		end

		function [varargout] = triangleArea (this, varargin)
			%triangleArea           Return area of each triangle
			%
			%  A = triangleArea(this) returns a F-by-1 matrix containing the area
			%  of each of the F triangular triangles in the mesh.
			%
			%  N = triangleArea(this, SI) returns the area of the triangles
			%  indexed by vector SI.

			if isscalar(this)
				if nargin < 2
					SI = 1:this.numTriangles;
				else
					SI = varargin{1};
				end
				P = this.tri.Points;
				F = this.tri.ConnectivityList;
				varargout{1} = triangleAreas(P(F(SI,1),:), P(F(SI,2),:), P(F(SI,3),:));
			else
				varargout = arrayfun(@(x)triangleAreas(x,varargin{:}), this, 'UniformOutput', false);
			end
		end

		function A = regionArea (this, V)
			%regionArea         Return area of a region on the mesh
			%
			%  A = regionArea(this, V), given a column vector of node indices,
			%  returns the area of the region defined by that set of nodes,
			%  i.e., the sum of the areas of the triangles enclosed by them.
			%  The length of V should be < N, where N is the number of
			%  nodes in the mesh. If the length of V is equal to N, V is
			%  considered as a region vector, whose unique values
			%  represents different regions in the mesh, and nodes
			%  marked as 0 represent the background. In this case, the
			%  function returns the area of each region.

			mustBeScalar(this);
			mustBeVector(V);
			mustBeInteger(V);
			N = this(1).numNodes;
			if length(V) == N
				mustBeNonnegative(V);
				A = unique(V);
				A(A==0) = [];
			else
				mustBePositive(V);
				mustBeLessThanOrEqual(V, N);
				V2 = zeros(N, 1);
				V2(V) = 1;
				V = V2;
				clear V2
				A = 1;
			end

			P = this(1).tri.Points;
			F = this(1).tri.ConnectivityList;
			AA = triangleAreas(P(F(:,1),:), P(F(:,2),:), P(F(:,3),:));
			V = V(F);
			for i=1:length(A)
				A(i) = sum(AA(all(V == A(i), 2)));
			end
		end

		function [varargout] = nodeArea (this, varargin)
			%nodeArea           Return "area" of each node
			%
			%  A = nodeArea(this) returns a V-by-1 matrix containing the
			%  area at each of the V nodes of the mesh. Area at a
			%  node is defined as the sum of the areas of all triangles
			%  shared by that node, divided by 3.
			%
			%  N = nodeArea(this, SI) returns the area of the nodes
			%  indexed by vector SI.

			if isscalar(this)
				A = triangleArea(this);
				A = accumarray(this.tri.ConnectivityList(:), repmat(A,3,1)) ./ 3.0;
				if nargin > 1
					A = A(varargin{1});
				end
				varargout{1} = A;
			else
				varargout = arrayfun(@(x)nodeArea(x,varargin{:}), this, 'UniformOutput', false);
			end
		end

		function [edge, node] = sharedEdges (this)
			%sharedEdges      Shared edges in mesh
			%
			%  [EDGE, NODE] = sharedEdges(MESH) returns a list of all mesh
			%  edges which are shared by two triangles, and a list of pairs
			%  of nodes on the opposite sides of each triangle.
			face		= sort(this.triangle,2);
			node		= [face(:,3); face(:,1); face(:,2)];
			[edge,~,j]	= unique([face(:,1:2); face(:,2:3); face(:,[1,3])], 'rows');
			bord		= accumarray(j,1) == 1;
			edge(bord,:)= [];
			j(ismember(j, find(bord))) = [];
			[~,idx]		= sort(j);
			node		= reshape(node(idx), 2, [])';
		end

		function this = inflate (this, niters)
			%inflate         Inflate a mesh
			%
			%  IM = inflate(this) inflates a mesh this and returns the
			%  inflated mesh IM.
			%
			%  IM = inflate(this, NITERS) allows to define the number of
			%  inflating interations.

			%  Code taken from SPM_MESH_INFLATE
			%  Copyright (C) 2009-2011 Wellcome Trust Centre for Neuroimaging

			if nargin > 1
				mustBeScalar(niters);
				mustBeInteger(niters);
				mustBePositive(niters);
			else
				niters = Inf;
			end

			if isa(this, 'matlab.mixin.Copyable')
				this = copy(this);
			end

			for i=1:numel(this)
				% Parameters
				n = this(i).numNodes;
				v = this(i).tri.Points;
				b = 0.5;
				w = 0.05;
				if isinf(niters)
					niterations = floor(n * 0.003 - 2);
				else
					niterations = niters;
				end

				% Compute (normalised) adjacency matrix
				A = this(i).neighborMatrix;
				A = sparse(1:n, 1:n, 1./sum(A,2)) * A;

				% Compute bounding box
				minxyz = min(v);
				maxxyz = max(v);

				% Iteratively apply forces to nodes
				for j=1:niterations

					% Compute unit normals
					N = this(i).nodeNormals;

					% Compute smoothing force
					mv = A*v - v;

					% Update nodes position
					v = v + b * (w*repmat(sum(mv.*N,2),1,3).*N + (1-w)*mv);
					v = mean((maxxyz - minxyz)./(max(v) - min(v))) * v;
					this(i) = setTriangulation(this(i), v, this(i).tri.ConnectivityList);
				end
			end
		end

		function this = smoothMesh (this, niters, strength)
			%smoothMesh         Smooth a mesh or mesh-based node-wise data
			%
			%  SM = smoothMesh(MESH, NITERS, STRENGTH) iteratively smooths
			%  a mesh this by pulling the location of each node towards the
			%  center of gravity of the attached triangles, and returns the
			%  smoothed mesh SM.
			%
			%  NITERS specifies the number of interations to perform and
			%  defaults to 1.
			%
			%  STRENGTH is a scalar from 0 to 1, specifying how much each
			%  node, at each iteration, should be pulled towards the
			%  center of gravity of the attached triangle. STRENGTH defaults to
			%  1.

			arguments
				this(1,:)		ni.space.surface.Mesh
				niters(1,1)		double {mustBeInteger, mustBePositive} = 1
				strength(1,1)	double {mustBeReal, mustBeGreaterThanOrEqual(strength, 0), mustBeLessThanOrEqual(strength, 1)} = 1
			end

			if isa(this, 'matlab.mixin.Copyable')
				this = copy(this);
			end

			for i=1:numel(this)
				interior = ~onBorder(this(i));
				[N,F]    = nodeTriangleMatrix(this(i));
				for j=1:niters
					triangleCenter = triangleCenter(this(i));
					triangleAreav  = triangleArea(this(i));
					nodearea   = accumarray(this(i).tri.ConnectivityList(:), repmat(triangleAreav,3,1));
					center     = bsxfun(@times, triangleCenter(F,:), triangleAreav(F) ./ nodearea(N));
					center     = [accumarray(N, center(:,1)), accumarray(N, center(:,2)), accumarray(N, center(:,3))];
					this(i).node(interior,:) = this(i).node(interior,:) .* (1 - strength) + center .* strength;
				end
			end
		end

		function [varargout] = nearestNeighbor (this, loc)
			% nearestNeighbor  Search for the node closest to the specified location
			%    PI = nearestNeighbor(DT, QX)  returns the index of nearest node in
			%    the mesh for each query point location in QX. The matrix QX
			%    is of size N-by-3, N being the number of query points. PI
			%    is a column vector of node indexes. The length of PI is
			%    equal to the number of query points N.
			%
			%    [PI, DIST] = nearestNeighbor(...) also returns a column
			%    vector DIST containing distances of each point in QX from
			%    its nearest node.

			mustBeReal(loc);
			mustBeFinite(loc);
			mustBeMatrix(loc);
			mustBeSized(loc, 3, 2);

			if isscalar(this)
				[varargout{1},D] = nearestNeighbor(this.tri, loc);
				if nargout > 1
					varargout{2} = D;
				end
			else
				varargout = cellfun(@(x)nearestNeighbor(x,loc), {this.tri}, 'UniformOutput', false);
			end
		end

		function d = distanceMatrix (this, maxDistance, mask)
			%distanceMatrix    Matrix of geodesic distances
			%
			%    DIST = distanceMatrix(MESH, MAXDISTANCE), called with a
			%    mesh MESH with N nodes, returns an N-by-N sparse matrix of
			%    distances among nodes up to MAXDISTANCE mm. DIST will
			%    contain zeros for all node combinations farther away than
			%    DIST mm.
			%
			%    DIST = distancesWithin(MESH, MAXDISTANCE, MASK), where
			%    MASK is a M-length vector of node indices or a N-length
			%    logical vector identifying M nodes, excludes the other
			%    nodes from the computation.
			%
			%    Note that distances are computed along the shortest path
			%    on the surface mesh using the geodesic algorithm.

			arguments
				this(1,1)			ni.space.surface.Mesh
				maxDistance(1,1)	double {mustBeReal, mustBeFinite, mustBePositive}
				mask(1,:)			{mustBeNumericOrLogical} = []
			end

			gd = find(this.precomputedDistanceMatrix, this, maxDistance, mask);
			if isempty(gd)
				gd = ni.space.surface.GeodesicDistances.compute(this, maxDistance, mask);
				this.precomputedDistanceMatrix = gd;
			end
			d = gd.distance;
		end

		function [varargout] = distancesWithin (this, maxDist, srcNode)
			%distancesWithin    Identify distance of nodes around a target
			%
			%    DIST = distancesWithin(MESH, MAXDISTANCE), called with a
			%    mesh MESH with N nodes, returns an N-by-N sparse matrix of
			%    distances among nodes up to MAXDISTANCE mm. DIST will
			%    contain zeros for all node combinations farther away than
			%    DIST mm.
			%
			%    DIST = distancesWithin(MESH, MAXDISTANCE, TARGET), where
			%    TARGET is a M-length vector of node indices, returns a
			%    sparse N-by-M matrix of distances between the M target
			%    nodes and all other nodes, up to MAXDISTANCE mm. DIST will
			%    contain zeros for all node combinations farther away than
			%    DIST mm.
			%
			%    Note that distances are computed along the shortest path
			%    on the surface mesh using the geodesic algorithm.

			arguments
				this(1,1)			ni.space.surface.Mesh
				maxDist(1,1)		double {mustBeReal, mustBeFinite, mustBePositive}
				srcNode(1,:)		double {mustBeInteger, mustBePositive} = []
			end

			mustBeLessThanOrEqual(srcNode, this.numNodes);
			createGeodesicHelper(this);
			[varargout{1:max(1,nargout)}] = alldist(this.geodesicHelper, srcNode, maxDist);
		end

		function this = transform (this, mat)
			%TRANSFORM          Apply an affine transformation to a mesh
			%
			%  this = TRANSFORM(this, MAT) applies an affine transformation to the
			%  node coordinates in the mesh. The transformation is
			%  specified through a 4-by-4 matrix.

			mustBeReal(mat);
			mustBeFinite(mat);
			mustBeSized(mat, [4 4]);
			for i=1:numel(this)
				this(i).node = (mat(1:3,:) * [this(i).node, ones(this(i).numNodes,1)]')';
			end
		end
	end

	methods (Access = protected)
		function this = onGetSurface (this)
		end

		function ref = onGetReference (this)
			ref = ni.reference.surface.Surface(this);
		end

		function onFlush (this)
			this.geodesicHelper = [];
			this.precomputedDistanceMatrix(:) = [];
		end

		function x = getComparable (this)
			x = [ getComparable@ni.space.surface.Triangulation(this), ...
				[double([this.dataSpace]); double([this.geometricType]);
				cellfun(@(x)sum(x * [1; 10; 100]), {this.node})]'];
		end

		function that = checkJoinProperties (that, this)
			if ~isscalar(unique([this.dataSpace])) ...
					|| ~isscalar(unique([this.geometricType]))
				error("You cannot join surface meshes with different data spaces or geometric types.");
			end
			that.dataSpace = this(1).dataSpace;
			that.geometricType = this(1).geometricType;
			that = checkJoinProperties@ni.space.surface.Triangulation(that, this);
		end

		function that = joinObjects (this)
			n = [0, cumsum([this.numNodes])];
			f = [0, cumsum([this.numTriangles])];
			nodes = zeros(n(end), 3);
			faces = zeros(f(end), 3);
			for i=1:numel(this)
				nodes((n(i)+1):n(i+1),:) = this(i).tri.Points;
				faces((f(i)+1):f(i+1),:) = this(i).tri.ConnectivityList + n(i);
			end
			that = ni.space.surface.Mesh(nodes, faces);
			that = checkJoinProperties(that, this);
		end

		function mm = computeLocation (this, idx)
			mm = this.node(idx,:);
		end

		function d = computeDistanceBetween (this, nodeIdx)
			createGeodesicHelper(this);
			d = dist(this.geodesicHelper, nodeIdx);
		end

		function d = computeDistance (this, srcNode, dstNode)
			createGeodesicHelper(this);
			if length(srcNode) < length(dstNode)
				d = dist2(this.geodesicHelper, srcNode, dstNode)';
			else
				d = dist2(this.geodesicHelper, dstNode, srcNode);
			end
		end

		function [E, D] = computeNeighborDistances (this, idx)
			[E, D] = computeNeighborDistances@ni.space.surface.Triangulation(this, idx);
			[E2, D2] = computeNeighbor2Distances(this);
			if ~isempty(idx)
				[~,E2] = ismember(E2, idx);
				valid = all(E2>0, 2);
				E2 = E2(valid,:);
				D2 = D2(valid);
			end
			E = [E; E2];
			D = [D; D2];
		end

		function [edges, dist] = computeNeighbor2Distances (this)
			arguments
				this(1,1)		ni.space.surface.Mesh
			end

			[edges, nodes]	= sharedEdges(this);
			neigh1Coord		= this.node(edges(:,1),:);
			neigh2Coord		= this.node(edges(:,2),:);
			baseCoord		= this.node(nodes(:,1),:);
			farCoord		= this.node(nodes(:,2),:);

			[abhat, abmag]	= normal(neigh2Coord - neigh1Coord);
			ac				= farCoord - neigh1Coord;
			ad				= abhat .* dot(abhat, ac);
			d				= neigh1Coord + ad;
			ea				= neigh1Coord - baseCoord;
			tempvec			= abhat .* dot(abhat, ea);
			[efhat, efmag]	= normal(ea - tempvec);
			cdmag			= len(d - farCoord);
			g				= d + efhat .* cdmag;
			eg				= g - baseCoord;
			tempmag			= efmag ./ (efmag + cdmag);
			eh				= eg .* tempmag;
			ah				= eh - ea;
			dist			= dot(ah, abhat);
			valid			= dist > 0 & dist < abmag;
			edges			= nodes(valid,:);
			dist			= dist(valid);
		end

		function data = smoothData (this, data, mask, fwhm, arg)
			W = computeSmoothingWeights(this, mask, fwhm, arg)';
			isDouble = isa(data, 'double');
			if ~isDouble
				c = class(data);
				data = double(data);
			end
			for i=1:size(data,1)
				data(i,mask) = data(i,mask) * W;
			end
			if ~isDouble
				data = feval(c, data);
			end
		end
	end

	methods (Access = private)
		function createGeodesicHelper (this)
			this.geodesicHelper = ni.space.surface.geodesic(this.node', this.triangle');
		end

		function d = computeSmoothingWeights (this, mask, fwhm, arg)
			s		= fwhm/sqrt(8*log(2));	% FWHM -> Gaussian parameter
			maxDist = s * 3;				% The farthest node I want to smooth with
			n		= sum(mask);			% Number of nodes in mask

			% Compute areas if requested (a will be a column vector)
			if arg.scaleByNodeArea
				a = nodeArea(this);
				a = a(mask);
			else
				a = 1;
			end

			% Verify if pre-computed distances are available
			% Otherwise calculate distances within the limits
			if ~isempty(arg.precomputedDistances)
				arg.precomputedDistances = find(arg.precomputedDistances, this, maxDist, mask);
				if isempty(arg.precomputedDistances)
					warning('ni:surface:distances', 'Precomputed distances cannot be used for %s with FWHM = %g mm: computing distances on the mesh.', ...
						string(this.brainStructure), fwhm);
				end
			end
			if ~isempty(arg.precomputedDistances)
				d = arg.precomputedDistances.distance;
			else
				d = distanceMatrix(this, maxDist, mask);
			end

			% Remove rows and columns outside mask
			d = d(mask, mask);

			% d is a n-by-n sparse matrix, thus nodes outside
			% the limits hold a zero value, not NaN. So we cannot apply
			% the exp operator. So we will convert the sparse matrix to
			% a vector, we will manually add zero elements to the
			% diagonal, we exponentiate and then put back into a sparse
			% matrix.

			% Convert to a vector
			[r, c, d] = find(d);

			% Add zeros along the main diagonal
			r = [r; (1:n)'];
			c = [c; (1:n)'];
			d = [d; zeros(n,1)];

			% Compute the contribution of each node (columns of d)
			% to each other node (rows of d)
			% f(d) = exp(-d^2 / (2 * s^2))
			denom	= 2 * s * s;
			d		= exp(- d .* d ./ denom);

			% Put back into a sparse matrix
			d		= sparse(r, c, d, n, n);

			% Weight the smoothing weights by the area of the receiving
			% nodes (rows of d)
			d		= d .* a;

			% Weight again so that each sending node (columns of d) give
			% a total contribution equal to its area
			d		= d ./ sum(d,1) .* a';

			% Weight so that each receiving node (rows of d) receive a
			% total contribution equal to 1
			d		= d ./ sum(d,2);
		end
	end
end

function l = len (v)
	l = sqrt(sum(v.^2, 2));
end

function [v, l] = normal (v)
	l = len(v);
	valid = l ~= 0;
	v(valid,:) = v(valid,:) ./ l(valid);
end

function d = dot (v1, v2)
	d = sum(v1 .* v2, 2);
end

function area = triangleAreas (p1, p2, p3)
	% Compute the area of a triangle (copied from VTK).
	a = sum((p1-p2).^2, 2);
	b = sum((p2-p3).^2, 2);
	c = sum((p3-p1).^2, 2);
	area = (0.25 .* sqrt(abs(4.0 .* a .*c - (a-b+c).*(a-b+c))));
end

function mustBeScalar (val)
	if ~isscalar(val)
		error('Value must be scalar.');
	end
end

function mustBeVector (val, n)
	if ~isvector(val)
		error('Value must be a vector.');
	end
	if nargin > 1 && length(val) ~= n
		error('Value must have %d elements, but has %d.', n, length(val));
	end
end

function mustBeMatrix (val)
	if ~ismatrix(val)
		error('Value must be a matrix.');
	end
end

function mustBeSized (val, siz, dim)
	if nargin < 3
		vsiz = size(val);
		if ~isequal(siz, vsiz)
			str1 = sprintf('%d-by-', siz);
			str2 = sprintf('%d-by-', vsiz);
			error('Values must be [%s] but is [%s].', str1(1:end-4), str2(1:end-4));
		end
	else
		vsiz = size(val, dim);
		if ~isequal(siz, vsiz)
			if siz == 1
				error('Value must have 1 element in dimension %d, but has %d.', dim, vsiz);
			else
				error('Value must have %d elements in dimension %d, but has %d.', siz, dim, vsiz);
			end
		end
	end
end
