classdef GeodesicDistances
	properties (GetAccess = public, SetAccess = private)
		numNodes(1,1)		double {mustBeInteger, mustBePositive} = 1
		hemisphere(1,1)		ni.types.Hemisphere
		maxDistance(1,1)	double {mustBeFinite, mustBeNonnegative, mustBeFinite} = 0
		mask(1,:)			logical
		distance(:,:)		double
	end

	methods (Static)
		function this = compute (mesh, maxDistance, mask)
			arguments
				mesh(1,1)			ni.space.surface.Mesh
				maxDistance(1,1)	double {mustBeFinite, mustBeNonnegative, mustBeFinite}
				mask(1,:)			{mustBeNumericOrLogical} = []
			end

			this				= ni.space.surface.GeodesicDistances;
			this.numNodes		= mesh.numNodes;
			this.hemisphere		= mesh.brainStructure.hemisphere;
			this.maxDistance	= maxDistance;
			this.mask			= index2logical(mask, mesh.numNodes);

			[row, col, d]		= distancesWithin(mesh, maxDistance, find(mask));
			if isempty(mask)
				this.distance	= sparse(row, col, d, mesh.numNodes, mesh.numNodes);
			else
				if islogical(mask)
					mask		= find(mask);
				end
				select			= ismember(row, mask);
				this.distance	= sparse(row(select), mask(col(select)), d(select), ...
					mesh.numNodes, mesh.numNodes);
			end
		end
	end

	methods (Access = private)
		function this = GeodesicDistances
		end
	end

	methods
		function this = find (this, mesh, maxDistance, mask)
			arguments
				this(1,:)			ni.space.surface.GeodesicDistances
				mesh(1,1)			ni.space.surface.Mesh
				maxDistance(1,1)	double {mustBeFinite, mustBeNonnegative, mustBeFinite}
				mask(1,:)			{mustBeNumericOrLogical} = []
			end

			mask = index2logical(mask, mesh.numNodes);
			j = mesh.numNodes == [this.numNodes] & ...
				mesh.brainStructure.hemisphere == [this.hemisphere] & ...
				maxDistance <= [this.maxDistance];
			this = this(j);
			this = this(arrayfun(@(x)all(x.mask(mask)), this));
			[~,j] = max([this.maxDistance]);
			this = this(j);
			if ~isempty(this)
				this.distance(~mask,~mask) = 0;
				this.distance(this.distance > maxDistance) = 0;
			end
		end

		function save (this, fileName)
			arguments
				this(1,:)		ni.space.surface.GeodesicDistances
				fileName(1,1)	string {mustBeNonzeroLengthText}
			end

			fileName = io.abspath(fileName);
			io.mkdir(fileparts(fileName));

			F = stream.writer(fileName, 'endianness', 'L', 'compressed', true);
			write(F, "GEOD%1");
			write(F, uint32(length(this)));
			for i=1:length(this)
				write(F, uint32(this(i).numNodes));
				write(F, uint32(nnz(this(i).distance)));
				write(F, extractBefore(string(this(i).hemisphere),2));
				write(F, single(this(i).maxDistance));
				writeMask(F, this(i).mask);
				[r,c,v] = find(this(i).distance);
				write(F, uint32(r));
				write(F, uint32(c));
				write(F, single(v));
			end
		end
	end

	methods (Static)
		function this = load (fileName)
			arguments
				fileName(1,1)		string {mustBeFile}
			end

			this = ni.space.surface.GeodesicDistances.empty;

			F = stream.reader(fileName, 'endianness', 'L', 'compressed', true);
			magic = read(F, "char", 6);
			if magic ~= "GEOD%1"
				error('Invalid geodesic distance file "%s".', fileName);
			end
			numMeshes = read(F, "uint32", 1);
			for i=1:numMeshes
				this(i) = ni.space.surface.GeodesicDistances;
				this(i).numNodes = read(F, "uint32", 1);
				nnz = read(F, "uint32", 1);
				this(i).hemisphere = ni.types.Hemisphere(read(F, "char", 1));
				this(i).maxDistance = read(F, "single", 1);
				this(i).mask = readMask(F, this(i).numNodes);
				r = read(F, "uint32", nnz);
				c = read(F, "uint32", nnz);
				v = double(read(F, "single", nnz));
				this(i).distance = sparse(r, c, v, this(i).numNodes, this(i).numNodes);
			end
		end
	end
end

function mask = index2logical (mask, n)
	if isempty(mask)
		mask = true(1, n);
	elseif islogical(mask)
		assert(length(mask) == n, "Array dimension mismatch.");
	else
		mustBeInteger(mask);
		mustBePositive(mask);
		mustBeLessThanOrEqual(mask, n);
		idx = false(1, n);
		idx(mask) = true;
		mask = idx;
	end
end

function writeMask (F, msk)
	n = ceil(length(msk) / 8)*8;
	msk(end+1:n) = 0;
	msk = uint8(sum(reshape(msk, 8, []) .* (2 .^ (0:7))', 1));
	write(F, msk);
end

function msk = readMask (F, numNodes)
	n = ceil(numNodes / 8);
	msk = read(F, "uint8", n);
	msk = [bitget(msk,1); bitget(msk,2); bitget(msk,3); bitget(msk,4); bitget(msk,5); bitget(msk,6); bitget(msk,7); bitget(msk,8)];
	msk = logical(msk(:)');
	msk = msk(1:numNodes);
end