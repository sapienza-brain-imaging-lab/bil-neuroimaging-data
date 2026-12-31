classdef CompositeGeometry < ni.space.Geometry
	properties (GetAccess = public, SetAccess = immutable)
		geometries(1,:)		ni.space.Geometry = ni.space.NullGeometry.empty
	end

	properties (GetAccess = private, SetAccess = immutable)
		indices
	end

	methods
		function this = CompositeGeometry (geometries)
			arguments
				geometries(1,:)		ni.space.Geometry = ni.space.NullGeometry.empty
			end

			this = this@ni.space.Geometry(sum([geometries.numNodes]));
			this.geometries = geometries;
			this.indices = arrayfun(@(x,y)[repmat(x,1,y.numNodes);1:y.numNodes], 1:length(geometries), geometries, UniformOutput=false);
			this.indices = cat(2, this.indices{:});
		end
	end

	methods (Access = protected)
		function that = joinObjects (this)
			that = ni.space.CompositeGeometry([this.geometries]);
		end

		function mm = computeLocation (this, idx)
			mm = NaN(length(idx), 3);
			idx = this.indices(:, idx);
			[k,~,kidx] = unique(idx(1,:));
			for i=1:length(k)
				j = kidx == i;
				mm(j,:) = computeLocation(this.geometries(k(i)), idx(2,j));
			end
		end

		function dist = computeDistanceBetween (this, node)
			n = length(node);
			dist = NaN(1, n*(n-1)/2);
			node = this.indices(:, node);
			geomIndex = repmat(node(1,:), n, 1);
			geomIndex(geomIndex ~= geomIndex') = 0;
			geomIndex = geomIndex(tril(true(n), -1));
			[g,~,gidx] = unique(geomIndex);
			for i=1:length(g)
				if g(i) > 0
					dist(gidx == i) = computeDistanceBetween(this.geometries(g(i)), node(2, node(1,:) == g(i)));
				end
			end
		end

		function dist = computeDistance (this, src, dst)
			dist = NaN(length(src), length(dst));
			src = this.indices(:, src);
			dst = this.indices(:, dst);
			for i=1:length(this.geometries)
				rows = src(1,:) == i;
				cols = dst(1,:) == i;
				if any(rows) && any(cols)
					dist(rows' & cols) = computeDistance(this.geometries(i), src(2,rows), dst(2,cols));
				end
			end
		end

		function [E, D] = computeNeighborDistances (this, idx)
			if isempty(idx)
				idx = this.indices;
			else
				idx = this.indices(:,idx);
			end
			n = [0, cumsum([this.geometries.numNodes])];
			E = cell(size(this.geometries));
			D = E;
			[g,~,gidx] = unique(idx(1,:));
			for i=1:length(g)
				[E{g(i)}, D{g(i)}] = computeNeighborDistances(this.geometries(g(i)), idx(2,gidx==i));
				E{g(i)} = E{g(i)} + n(g(i));
			end
			E = cat(1, E{:});
			D = cat(1, D{:});
		end

		function E = computeEdges (this, idx)
			if isempty(idx)
				idx = this.indices;
			else
				idx = this.indices(:,idx);
			end
			n = [0, cumsum([this.geometries.numNodes])];
			E = cell(size(this.geometries));
			[g,~,gidx] = unique(idx(1,:));
			for i=1:length(g)
				E{g(i)} = computeEdges(this.geometries(g(i)), idx(2,gidx==i));
				E{g(i)} = E{g(i)} + n(g(i));
			end
			E = cat(1, E{:});
		end

		function flag = isConnected (this, edge)
			geomIdx = this.indices(1, edge(:,1));
			valid = geomIdx == this.indices(1, edge(:,2));
			geomIdx = geomIdx(valid);
			nodeIdx = reshape(this.indices(2, edge(valid,:)), [], 2);

			[g,~,gidx] = unique(geomIdx);
			gflag = false(size(geomIdx));
			for i=1:length(g)
				j = gidx == i;
				gflag(j) = isConnected(this.geometries(g(i)), nodeIdx(j,:));
			end

			flag = false(size(edge,1),1);
			flag(valid) = gflag;
		end

		function neigh = computeNeighborMatrix (this, idx)
			neigh = arrayfun(@(G)computeNeighborMatrix(G,[]), this.geometries, UniformOutput=false);
			neigh = blkdiag(neigh{:});
			if ~isempty(idx)
				neigh = neigh(idx,idx);
			end
		end

		function mask = erodeMask (this, mask)
			n = [0, cumsum([this.geometries.numNodes])];
			for i=unique(this.indices(1, mask))
				j = (n(i)+1):n(i+1);
				mask(j) = erodeMask(this.geometries(i), mask(j));
			end
		end

		function mask = dilateMask (this, mask)
			n = [0, cumsum([this.geometries.numNodes])];
			for i=unique(this.indices(1, mask))
				j = (n(i)+1):n(i+1);
				mask(j) = dilateMask(this.geometries(i), mask(j));
			end
		end

		function clu = clusterizeMask (this, mask)
			clu = zeros(size(mask));
			n = [0, cumsum([this.geometries.numNodes])];
			for i=unique(this.indices(1, mask))
				j = (n(i)+1):n(i+1);
				clum = clusterizeMask(this, mask(j));
				clum(clum > 0) = clum(clum > 0) + max(clu);
				clu(j) = clum;
			end
		end

		function mask = findPeaks (this, data, mask)
			n = [0, cumsum([this.geometries.numNodes])];
			for i=unique(this.indices(1, mask))
				j = (n(i)+1):n(i+1);
				mask(j) = findPeaks(this.geometries(i), data(j), mask(j));
			end
		end

		function [bas, gpeak] = computeWatershed (this, data, mask, peak)
			bas = zeros(size(mask));
			gpeak = cell(size(this.geometries));
			peak = this.indices(:, peak);
			n = [0, cumsum([this.geometries.numNodes])];
			for i=unique(this.indices(1, mask))
				j = (n(i)+1):n(i+1);
				[gbas, gpeak{i}] = computeWatershed(this.geometries(i), data(j), mask(j), peak(2,peak(1,:)==i));
				gbas(gbas > 0) = gbas(gbas > 0) + max(bas);
				bas(j) = gbas;
				gpeak{i} = gpeak{i} + n(i);
			end
			gpeak = cat(1, gpeak{:});
		end

		function b = computeBorders (this, data)
			b = false(size(data));
			n = [0, cumsum([this.geometries.numNodes])];
			for i=1:length(this.geometries)
				j = (n(i)+1):n(i+1);
				b(j) = dilateMask(this.geometries(i), data(j));
			end
		end

		function y = smoothData (this, data, mask, fwhm, arg)
			y = NaN(size(data));
			n = [0, cumsum([this.geometries.numNodes])];
			for i=unique(this.indices(1, mask))
				j = (n(i)+1):n(i+1);
				y(j) = smoothData(this.geometries(i), data(j), mask(j), fwhm, arg);
			end
		end
	end
end