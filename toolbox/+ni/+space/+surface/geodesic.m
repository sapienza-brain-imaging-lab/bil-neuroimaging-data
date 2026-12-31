classdef geodesic < handle
	properties (GetAccess = public, SetAccess = immutable, Transient)
		id
		numVertices
	end
	
	methods
		function this = geodesic (vertices, faces)
			%GEODESIC     Build a geodesic object
			%
			%  G = GEODESIC(V, F) builds a triangular mesh representation.
			%  V is an 3-by-N matrix containing the XYZ locations of the N
			%  vertices of the MESH. F is an 3-by-M matrix containing the
			%  vertex indices of the 3 vertices forming each of the M faces
			%  of the mesh. Vertex indices must be in the range [1...N].
			%
			%  G will be a geodesic object, which can be used to compute
			%  geodesic distances on the mesh.
			
			arguments
				vertices(3,:)	double {mustBeReal, mustBeFinite}
				faces(3,:)		double {mustBeInteger, mustBePositive}
			end
			
			this.numVertices = size(vertices,2);
			assert(all(faces(:) <= this.numVertices), 'Vertex indices out of range.');
			this.id = geodesic_mex('create', vertices, uint32(faces) - 1);
		end
		
		function delete (this)
			try %#ok<TRYNC>
				geodesic_mex('delete', this.id);
			end
		end
		
		function d = dist (this, sources)
			%DIST    Compute distances between a set of vertices
			%
			%  D = DIST(G, SOURCES), where G is a geodesic object and
			%  SOURCES is a vector of N vertex indices, computes the exact
			%  geodesic distances between each pair of vertices in SOURCES,
			%  as a 1-by-(N*(N-1)/2) row vector, corresponding to the 
			%  N*(N-1)/2 pairs of vertices in SOURCES, i.e., as the lower 
			%  left triangle of the full M-by-M distance matrix in column 
			%  order. The SQUAREFORM function in the Statistics Toolbox can
			%  be used to convert from and to a symmetric M-by-M matrix.
			
			arguments
				this(1,1)			ni.space.surface.geodesic
				sources(:,1)		double {mustBeNumericOrLogical}
			end
			
			sources = getIndices(this, sources);
			d = geodesic_mex('dist', this.id, sources);
		end
		
		function d = dist2 (this, sources, destinations)
			%DIST2    Compute distances between two sets of vertices
			%
			%  D = DIST(G, SOURCES, DESTINATIONS), where G is a geodesic 
			%  object and SOURCES and DESTINATIONS are two vectors of M and
			%  N vertex indices, respectively, computes the exact geodesic
			%  distances between each vertex in SOURCES and each vertex in
			%  DESTINATIONS, resulting in a N-by-M matrix.
			
			arguments
				this(1,1)			ni.space.surface.geodesic
				sources(:,1)		double {mustBeNumericOrLogical}
				destinations(:,1)	double {mustBeNumericOrLogical}
			end
			
			sources = getIndices(this, sources);
			destinations = getIndices(this, destinations);
			d = geodesic_mex('dist2', this.id, sources, destinations);
		end
		
		function [varargout] = alldist (this, sources, maxDistance)
			%ALLDIST    Compute distances from a set of vertices
			%
			%  D = ALLDIST(G, SOURCES), where G is a geodesic object and
			%  SOURCES is a vector of N vertex indices, computes the exact
			%  geodesic distances between each vertex in SOURCES and all
			%  vertices in the surface, resulting in a M-by-N matrix, where
			%  M is the number of vertices in the surface.
			%
			%  Warning: this method may be very slow, depending on the
			%  number of surface vertices. If you are not interested in ALL
			%  vertex-to-vertex distances, consider using the MAXDISTANCE
			%  parameter as documented below.
			%
			%  D = ALLDIST(G, SOURCES, MAXDISTANCE) limits distance
			%  computation to vertices at a maximum of MAXDISTANCE units
			%  from the source vertex. D will be an M-by-N sparse matrix,
			%  containing zeros for all distances above MAXDISTANCE.
			
			arguments
				this(1,1)			ni.space.surface.geodesic
				sources(:,1)		double {mustBeInteger, mustBePositive}
				maxDistance(1,1)	double {mustBeFinite, mustBeNonnegative, mustBeFinite} = 0
			end
			
			sources = getIndices(this, sources);
			if maxDistance == 0
				varargout{1} = geodesic_mex('propagate', this.id, sources);
			else
				output = geodesic_mex('propagate', this.id, sources, maxDistance);
				output(:, output(2,:) > maxDistance) = [];	% the algorithm goes slightly beyond the limit
				n = length(sources);
				[r,c] = ind2sub([this.numVertices, n], output(1,:)+1);
				if nargout < 3
					varargout{1} = sparse(r, c, output(2,:), this.numVertices, n);
				else
					varargout{1} = r;
					varargout{2} = c;
					varargout{3} = output(2,:);
				end
			end
		end
	end

	methods (Access = private)
		function ind = getIndices (this, mask)
			if isempty(mask)
				ind = uint32(0:this.numVertices-1);
			elseif islogical(mask)
				assert(length(mask) == this.numVertices, "Array dimension mismatch.");
				ind = uint32(find(mask))-1;
			else
				mustBeInteger(mask);
				mustBePositive(mask);
				mustBeLessThanOrEqual(mask, this.numVertices);
				ind = uint32(mask)-1;
			end
		end
	end
end
