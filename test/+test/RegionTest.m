classdef RegionTest < matlab.unittest.TestCase
	%REGIONTEST Test regions, the extraction of their data, and clusters

	properties (TestParameter)
		minPeakDistance = {0, 12}
	end

	properties
		volume
		location
	end

	methods (TestMethodSetup)
		function prepare (this)
			rng(1);
			this.volume = ni.space.volume.Volume([12 11 10]);
			this.volume.matrix = [2 0 0 -12; 0 2 0 -12; 0 0 2 -10; 0 0 0 1];
			[x, y, z] = ndgrid(1:12, 1:11, 1:10);
			this.location = [x(:), y(:), z(:)] * 2 + [-12 -12 -10];
		end
	end

	methods (Test)
		function sphere (this)
			S = createSphere([2 0 -2], 5);
			this.verifyEqual(getMask(S, brainModel(this.volume)), inSphere(this, [2 0 -2], 5));
		end

		function sphereOnSurface (this)
			% Distances are measured along the surface
			[x, y] = meshgrid(0:20, 0:20);
			mesh = ni.space.surface.Mesh([x(:), y(:), zeros(numel(x), 1)], delaunay(x(:), y(:)));
			mesh.brainStructure = ni.types.BrainStructure.CortexLeft;
			mesh.geometricType = ni.space.surface.GeometricType.MidThickness;
			S = createSphere([10 10 0], 3);
			D = apply(S, mesh);
			dist = sqrt((x(:) - 10).^2 + (y(:) - 10).^2)';
			this.verifyTrue(all(D.mask(dist < 2.5)));
			this.verifyFalse(any(D.mask(dist > 3)));
		end

		function logicalOperators (this)
			R = [createSphere([0 0 0], 6), createSphere([6 0 0], 6)];
			a = inSphere(this, [0 0 0], 6);
			b = inSphere(this, [6 0 0], 6);
			space = brainModel(this.volume);
			this.verifyEqual(getMask(ni.region.Or(R), space), a | b);
			this.verifyEqual(getMask(ni.region.And(R), space), a & b);
			this.verifyEqual(getMask(ni.region.Xor(R), space), xor(a, b));
			this.verifyError(@()ni.region.Xor(R(1)), ?MException);
			this.verifyError(@()ni.region.Xor(R([1 2 1])), ?MException);
		end

		function labels (this)
			X = randi([0 3], 1, this.volume.numNodes);
			rows = ni.types.dimensions.Labels("areas");
			rows.map.label = ni.types.Label(0:3, ["none", "V1", "V2", "V3"]);
			D = ni.reference.dataset.Label(ni.dataset.Dataset(rows, brainModel(this.volume), X), "areas");
			space = brainModel(this.volume);
			this.verifyEqual(getMask(ni.region.Label(D, Include=["V1", "V3"]), space), [X == 1; X == 3]);
			this.verifyEqual(getMask(ni.region.Label(D, Include=["V1", "V3"], Collapse=true), space), X == 1 | X == 3);
			this.verifyEqual(getMask(ni.region.Label(D, Exclude=["none", "V2"], Collapse=true), space), X == 1 | X == 3);
		end

		function reduce (this)
			% The voxels with the highest values are kept
			X = randn(1, this.volume.numNodes) + 10;
			D = ni.dataset.Dataset(ni.types.dimensions.Maps("map"), brainModel(this.volume), X);
			R = ni.region.Reduce(ni.region.Map(ni.reference.dataset.Map(D, "map")), maxFeatures=20);
			[~, j] = maxk(X, 20);
			this.verifyEqual(find(getMask(R, brainModel(this.volume))), sort(j));
		end

		function extraction (this)
			X = randn(30, this.volume.numNodes);
			D = ni.dataset.Dataset(ni.types.dimensions.Series(30), brainModel(this.volume), X);
			S = createSphere([2 0 -2], 5);
			Y = X(:, inSphere(this, [2 0 -2], 5));
			this.verifyEqual(extract(S, D, summaryFcn="mean").data, mean(Y, 2), 'AbsTol', 1e-10);
			this.verifyEqual(extract(S, D, summaryFcn="median").data, median(Y, 2), 'AbsTol', 1e-10);

			% First eigenvariate, as in spm_regions
			[u, s, v] = svd(Y, 'econ');
			u = u(:,1:2) .* sign(sum(v(:,1:2))) .* diag(s(1:2,1:2))' / sqrt(size(Y, 2));
			this.verifyEqual(extract(S, D, summaryFcn="eigen", numComponents=2).data, u, 'AbsTol', 1e-8);
		end

		function eigenimages (this)
			% Weights of the voxels in each component, zero outside the region
			X = randn(30, this.volume.numNodes);
			D = ni.dataset.Dataset(ni.types.dimensions.Series(30), brainModel(this.volume), X);
			mask = inSphere(this, [2 0 -2], 5);
			[~, ~, v] = svd(X(:,mask), 'econ');
			weight = zeros(2, this.volume.numNodes);
			weight(:,mask) = (v(:,1:2) .* sign(sum(v(:,1:2))))';
			I = eigenimages(extract(createSphere([2 0 -2], 5), D, summaryFcn="eigen", numComponents=2));
			this.verifyEqual(value(I.data), weight, 'AbsTol', 1e-8);
		end

		function basins (this, minPeakDistance)
			% Depth and volume above the highest point of the border
			[C, X] = clusterization(this, minPeakDistance=minPeakDistance);
			depth = zeros(size(C.basinSize));
			volume = depth;
			for i=1:length(depth)
				basin = C.basinMap == i;
				border = max(X(dilate(this.volume, basin) & ~basin));
				depth(i) = X(C.peakIndex(i)) - border;
				volume(i) = sum(max(X(basin) - border, 0));
			end
			this.assertGreaterThan(length(depth), 1);
			this.verifyEqual(C.basinDepth, depth, 'AbsTol', 1e-10);
			this.verifyEqual(C.basinVolume, volume, 'AbsTol', 1e-10);
		end

		function basinFilter (this, minPeakDistance)
			C = clusterization(this, minPeakDistance=minPeakDistance, minBasinSize=100);
			this.verifyGreaterThanOrEqual(C.basinSize, 100);
			this.verifyEqual(accumarray(C.basinMap(C.basinMap > 0)', 1)', C.basinSize);
		end
	end

	methods (Access = private)
		function mask = inSphere (this, center, radius)
			mask = sum((this.location - center).^2, 2)' <= radius^2;
		end

		function [C, X] = clusterization (this, varargin)
			X = zeros(this.volume.numVoxels);
			spm_smooth(randn(this.volume.numVoxels), X, [3 3 3]);
			X = X(:)' - min(X(:)) + 1;
			D = ni.dataset.Dataset(ni.types.dimensions.Maps("map"), brainModel(this.volume), X);
			C = ni.dataset.cluster.Clusterization(D, varargin{:});
		end
	end
end

function S = createSphere (center, radius)
	S = ni.region.Sphere;
	S.center = center;
	S.radius = radius;
end
