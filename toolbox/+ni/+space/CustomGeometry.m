classdef CustomGeometry < ni.space.NullGeometry
	properties (Access = private)
		location
		neighborMatrix
	end
	
	methods (Access = public)
		function this = CustomGeometry (location, neighborMatrix)
			arguments
				location(:,3)		double {mustBeReal}
				neighborMatrix(:,:)	logical
			end
			
			this = this@ni.space.NullGeometry(location);
			assert(isequal(size(neighborMatrix), [this.numNodes, this.numNodes]), ...
				"Invalid size of the neighbor matrix.");
			this.neighborMatrix = neighborMatrix;
		end
	end
	
	methods (Access = protected)
		function dist = computeDistanceBetween(this, nodeIdx)
			dist = computeDistance(this, nodeIdx, nodeIdx);
			dist = dist(tril(true(size(dist)), -1))';
		end

		function dist = computeDistance(this, srcNode, dstNode)
			dist = distances(graph(neighborDistances(this)), srcNode, dstNode);
		end
		
		function edge = computeEdges (this, idx)
			[i,j] = find(this.neighborMatrix);
			edge = [i,j];
			if ~isempty(idx)
				edge = edge(all(ismember(edge,idx),2),:);
			end
			[~,j] = min(edge, [], 2);
			edge(j==2,:) = edge(j==2, [2,1]);
			edge = unique(edge, 'rows');
		end
		
		function flag = isConnected (this, edge)
			flag = full(this.neighborMatrix(edge(:,1) + (edge(:,2)-1) * this.numNodes));
		end
		
		function neigh = computeNeighborMatrix (this, idx)
			neigh = this.neighborMatrix;
			if ~isempty(idx)
				neigh = neigh(idx,idx);
			end
		end
	end		
end
