classdef (ConstructOnLoad = false, HandleCompatible) Triangulation < ni.types.Surface
	%Triangulation             A 3D surface mesh
	%
	%  M = ni.space.surface.Triangulation(N, TRI) creates a 3D mesh with
	%  N nodes and a connectivity matrix TRI.
	%
	%  TRI is an m-by-3 matrix where m is the number of triangles.  Each
	%  row of TRI is a triangle defined by node IDs: node IDs range
	%  from 1 to N.
	%
	%  Unlike a ni.space.surface.Mesh object, a Triangulation object does
	%  not contain node position information.
	
	properties (GetAccess = public, SetAccess = private)
		numTriangles
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent)
		triangle
	end

	properties (GetAccess = protected, SetAccess = private)
		tri
	end

	methods
		function M = Triangulation (nodes, triangles)
			narginchk(1,2);
			if nargin == 1
				triangles	= nodes;
				nodes		= [];
				nnodes		= 0;
			elseif isscalar(nodes)
				nnodes		= nodes;
				nodes		= [];
			else
				nnodes		= size(nodes,1);
			end
			
			mustBeInteger(triangles);
			mustBePositive(triangles);
			mustBeFinite(triangles);
			maxvert = max(triangles(:));
			
			if isempty(nodes)
				if nnodes
					mustBeInteger(nnodes);
					mustBePositive(nnodes);
					mustBeFinite(nnodes);
					mustBeGreaterThanOrEqual(nnodes, maxvert);
				else
					nnodes = max(maxvert);
				end
				nodes = zeros(nnodes,3);
			else
				mustBeReal(nodes);
			end
			
			M = M@ni.types.Surface(nnodes);
			M = setTriangulation(M, nodes, triangles);
		end
				
		function f = get.triangle (M)
			f = M.tri.ConnectivityList;
		end
	end
	
	methods (Access = public, Sealed)
		function [varargout] = edges2triangles (M, varargin)
			%edges2triangles          Return triangles attached to an edge
			%
			%  F = edges2triangles(M, E), given an X-by-2 matrix of edges,
			%  containing in each row the indices of the two nodes
			%  sharing an edge, returns a cell array of triangle indexes,
			%  containing in each element the indices of the triangle(s)
			%  attached to that edge.
			
			if isscalar(M)
				varargout{1} = edgeAttachments(M.tri, varargin{:});
			else
				varargout = cellfun(@(x)edgeAttachments(x, varargin{:}), {M.tri}, 'UniformOutput', false);
			end
		end
		
		function [varargout] = nodes2triangles (M, varargin)
			%nodes2triangles        Return triangles attached to a node
			%
			%  F = nodes2triangles(M, V), given a V-by-1 array of
			%  node indices, returns an V-by-1 cell array containing
			%  vectors of triangle indices attached to each node.
			
			if isscalar(M)
				varargout{1} = vertexAttachments(M.tri, varargin{:});
			else
				varargout = cellfun(@(x)vertexAttachments(x, varargin{:}), {M.tri}, 'UniformOutput', false);
			end
		end
		
		function [varargout] = nodeTriangleMatrix (M)
			%nodeTriangleMatrix    Return triangles attached to a node
			%
			%  [N,F] = nodeTriangleMatrix(M) returns two column vectors N and
			%  F, each with n rows. Each row specifies the attachment of a
			%  given triangle with a given node, with N indexing into nodes
			%  andF into triangles, so that, for each given row i, triangle F(i) is
			%  attached to node N(i).
			%
			%  A = nodeTriangleMatrix(M) returns a matrix A so that A = [N,F].
			
			if isscalar(M)
				A = repmat((1:M.numTriangles)', 1, 3);
				if nargout == 2
					varargout = {M.triangle(:), A(:)};
				else
					varargout = {[M.triangle(:), A(:)]};
				end
			else
				varargout = arrayfun(@nodeTriangleMatrix, M, 'UniformOutput', false);
			end
		end
		
		function [varargout] = triangleNeighbors (M, varargin)
			%triangleNeighbors       Return triangle neighborhood information
			%
			%  N = triangleNeighbors(M) returns an F-by-3 matrix, containing,
			%  for each of the F triangles in the mesh, the indices of the
			%  three neighbor triangles. The matrix contains NaNs for triangles
			%  enclosed by boundary edges.
			%
			%  N = triangleNeighbors(M, F) returns neighbor triangles of the triangles
			%  whose indices are in the F-by-1 matrix F.
			
			if isscalar(M)
				varargout{1} = neighbors(M.tri, varargin{:});
			else
				varargout = cellfun(@(x)neighbors(x, varargin{:}), {M.tri}, 'UniformOutput', false);
			end
		end
		
		function [varargout] = numTriangleNeighbors (M)
			%numTriangleNeighbors    Return number of triangle neighbors
			%
			%  N = numTriangleNeighbors(M) returns a F-by-1 array containing
			%  the number of neighbor triangles of each of the F triangles in
			%  the mesh.
			
			if isscalar(M)
				varargout{1} = sum(~isnan(neighbors(M.tri)), 2);
			else
				varargout = cellfun(@(x)sum(~isnan(neighbors(x)), 2), {M.tri}, 'UniformOutput', false);
			end
		end
		
		function [varargout] = onBorder (M)
			%onBorder              Return border nodes and triangles
			%
			%  [V,F] = onBorder(M) returns two column vectors of logicals,
			%  specifying, for each node and triangle, respectively, if it is
			%  on a border of the mesh or not.
			
			if isscalar(M)
				e = freeBoundary(M.tri);
				nodeOnBorder = false(M.numNodes,1);
				nodeOnBorder(e) = true;
				if nargout > 1
					varargout{2} = false(M.numTriangles,1);
					a = vertexAttachments(M.tri, find(nodeOnBorder));
					varargout{2}([a{:}]) = true;
				end
				varargout{1} = nodeOnBorder;
			else
				varargout = arrayfun(@onBorder, M, 'UniformOutput', false);
			end
		end
		
		function [varargout] = connectedNodes (M)
			%onBorder              Return nodes which are part of triangles
			%
			%  F = connectedNodes(M) returns a column vector of logicals,
			%  specifying, for each node, if it is part of at least a
			%  triangle or not.
			
			if isscalar(M)
				varargout{1} = ismember(1:M.numNodes, M.triangle(:));
			else
				varargout = arrayfun(@connectedNodes, M, 'UniformOutput', false);
			end
		end
	end
	
	methods (Access = public)
		function M = extract (M, nodeidx)
			%extract        Extract a subset of the mesh
			%  M = extract(M, IDX) creates a new mesh topology containing
			%  only the nodes of M included in the index vector IDX.
			
			mustBeScalar(M);
			mustBeVector(nodeidx);
			n = M.numNodes;
			if islogical(nodeidx)
				mustBeSized(nodeidx, n);
				nodeidx = find(nodeidx);
			else
				mustBeInteger(nodeidx);
				mustBePositive(nodeidx);
				mustBeLessThanOrEqual(nodeidx, n);
				nodeidx = unique(nodeidx);
			end
			
			n2 = length(nodeidx);
			faces2 = zeros(n, 1);
			faces2(nodeidx) = 1:n2;
			f = M.tri.ConnectivityList;
			f = f(all(faces2(f) > 0,2),:);
			if size(f,1) == 1
				faces2 = faces2(f)';
			else
				faces2 = faces2(f);
			end
			
			if isa(M, 'matlab.mixin.Copyable')
				M = copy(M);
			end
			M = setTriangulation(M, M.tri.Points(nodeidx,:), faces2);
		end
	end
	
	methods (Access = protected, Sealed)
		function M = setTriangulation (M, nodes, triangles)
			W = warning('off', 'MATLAB:triangulation:PtsNotInTriWarnId');
			M.tri			= triangulation(triangles, nodes);
			M.numNodes		= size(M.tri.Points,1);
			M.numTriangles	= size(M.tri.ConnectivityList,1);
			warning(W);
		end	
	end
	
	methods (Access = protected)
		function x = getComparable (this)
			x = [this.numNodes;
				double([this.brainStructure]);
				double([this.topologicalType]);
				cellfun(@(x)sum(x * [1; 10; 100]), {this.triangle})]';
		end
		
		function that = checkJoinProperties (that, this)
			s = unique([this.brainStructure]);
			if isscalar(s)
				that.brainStructure = s;
			else
				s = [this.brainStructure];
				s = unique([s.structure]);
				if isscalar(s)
					that.brainStructure = ni.types.BrainStructure.get(s, ni.types.Hemisphere.Both);
				else
					error("You cannot combine surface meshes for different brain structures.");
				end
			end
			s = unique([this.topologicalType]);
			if isscalar(s)
				that.topologicalType = s;
			else
				that.topologicalType = ni.space.surface.TopologicalType.Unknown;
			end
		end
		
		function that = joinObjects (this)
			n = [0, cumsum([this.numNodes])];
			f = [0, cumsum([this.numTriangles])];
			nodes = zeros(n(end), 3);
			faces = zeros(f(end), 3);
			for i=1:numel(this)
				faces((f(i)+1):f(i+1),:) = this(i).tri.ConnectivityList + n(i);
			end
			that = ni.space.surface.Triangulation(nodes, faces);
			that = checkJoinProperties(that, this);
		end
		
		function edge = computeEdges (this, idx)
			edge = edges(this.tri);
			if ~isempty(idx)
				edge = edge(any(ismember(edge, idx),2),:);
			end
		end
		
		function flag = isConnected (this, edge)
			flag = isConnected(this.tri, edge);
		end
		
		function neigh = computeNeighborMatrix (this, idx)
			F = this.tri.ConnectivityList;
			E = [[F(:,1); F(:,1); F(:,2); F(:,2); F(:,3); F(:,3)], ...
				[F(:,2); F(:,3); F(:,1); F(:,3); F(:,1); F(:,2)]];
			if isempty(idx)
				n = this.numNodes;
			else
				n = length(idx);
				[~,E] = ismember(E, idx);
				E = E(all(E>0,2),:);
			end
			neigh = logical(sparse(E(:,1), E(:,2), 1, n, n));
		end
	end

	methods
		function save (this, fileName)
			arguments
				this(1,1)		ni.space.surface.Triangulation
				fileName(1,1)	string
			end

			F = stream.writer(fileName, 'endianness', 'L', 'compressed', true);
			write(F, uint32(this.numTriangles));
			write(F, uint32(this.triangle'));
		end
	end

	methods (Static)
		function this = load (fileName)
			arguments
				fileName(1,1)	string
			end

			F = stream.reader(fileName, 'endianness', 'L', 'compressed', true);
			n = read(F, "uint32", 1);
			t = read(F, "uint32", n*3);
			this = ni.space.surface.Triangulation(double(reshape(t, 3, [])'));
		end
	end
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
