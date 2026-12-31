classdef SurfaceTest < matlab.unittest.TestCase
	%SURFACETEST Test smoothing and precomputed distances of surface meshes
	%
	%    addpath('.../bil-neuroimaging-data/test')
	%    runtests('test.SurfaceTest')

	properties (TestParameter)
		fwhm = {4, 6, 8}
		precomputed = {false, true}
		structure = {'CortexLeft', 'CortexRight'}
	end

	methods (Test)
		function testSmoothingKernel (this, fwhm, precomputed)
			% On a flat grid, an impulse must become a Gaussian
			mesh = flatMesh("CortexLeft", 2);
			center = find(all(mesh.node == [30 30 0], 2));
			distance = vecnorm(mesh.node - mesh.node(center,:), 2, 2)';
			args = {};
			if precomputed
				args = {'precomputedDistances', ni.space.surface.GeodesicDistances.compute(mesh, 12)};
			end

			% Zeros are treated as missing data: use a constant background
			data = ones(1, mesh.numNodes);
			data(center) = 2;
			weight = smooth(mesh, data, fwhm, args{:}) - 1;

			near = distance < fwhm;
			expected = exp(-4 * log(2) * distance.^2 / fwhm^2);
			this.verifyEqual(weight(near) / weight(center), expected(near), 'AbsTol', 1e-3);
		end

		function testRepeatedSmoothing (this, fwhm)
			% The second time, the mesh uses the distances it has stored
			mesh = flatMesh("CortexLeft", 2);
			data = 100 + mod(1:mesh.numNodes, 7);
			first = smooth(mesh, data, fwhm);
			this.verifyEqual(smooth(mesh, data, fwhm), first, 'AbsTol', 1e-10);
		end

		function testPrecomputedHemisphere (this, structure)
			% Each hemisphere must get its own distances
			spacing = struct('CortexLeft', 2, 'CortexRight', 3);
			distances = [ ...
				ni.space.surface.GeodesicDistances.compute(flatMesh("CortexLeft", spacing.CortexLeft), 5), ...
				ni.space.surface.GeodesicDistances.compute(flatMesh("CortexRight", spacing.CortexRight), 5)];
			mesh = flatMesh(structure, spacing.(structure));

			found = find(distances, mesh, 5);
			this.verifySize(found, [1 1]);
			this.verifyEqual(found.hemisphere, mesh.brainStructure.hemisphere);
			this.verifyEqual(min(nonzeros(found.distance)), spacing.(structure), 'AbsTol', 1e-6);
		end

		function testWithoutSurface (this, structure)
			% Standard meshes have known triangles, but no distances
			density = ni.space.surface.MeshDensity.fsLR32k;
			space = ni.types.dimensions.BrainModel;
			space.structure = ni.types.structures.NodeSet(double(density));
			space.structure.brainStructure = structure;
			space.structure.nodeList = 1:double(density);
			D = ni.dataset.Dataset(ni.types.dimensions.Maps("map"), space, ones(1, double(density)));

			M = maps(D).map;
			this.verifyEqual(M.space.triangle, standardTopology(density, structure).triangle);
			this.verifyError(@()smooth(D, 6), "ni:noSurface");
			this.verifyError(@()smooth(M, 6), "ni:noSurface");
		end
	end
end

function mesh = flatMesh (structure, spacing)
	[x, y] = meshgrid((0:30) * spacing);
	mesh = ni.space.surface.Mesh([x(:), y(:), zeros(numel(x),1)], delaunay(x(:), y(:)));
	mesh.brainStructure = ni.types.BrainStructure(structure);
end
