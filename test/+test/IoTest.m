classdef IoTest < matlab.unittest.TestCase
	%IOTEST Save NIFTI, GIFTI and CIFTI files and read them again
	%
	%  Files are also read by MATLAB (niftiread) or SPM (spm_vol, gifti)

	properties (TestParameter)
		dataSpace = {'Unknown', 'Scanner', 'Aligned', 'MNI152NLin6Asym'}
	end

	properties (Constant)
		matrix = [2 0 0 -31; 0 2 0 -45; 0 0 2 -19; 0 0 0 1]
	end

	methods (TestMethodSetup)
		function prepare (this)
			this.applyFixture(matlab.unittest.fixtures.WorkingFolderFixture);
			rng(1);
		end
	end

	methods (Test)
		function niftiMap (this, dataSpace)
			V = createVolume(this);
			V.dataSpace = ni.types.DataSpace.(dataSpace);
			X = single(randn(1, V.numNodes));
			save(ni.dataset.Dataset(ni.types.dimensions.Maps("map"), brainModel(V), X), "map.nii");

			D = ni.load.dataset("map.nii");
			this.verifyEqual(single(value(D.data)), X);
			this.verifyEqual(D.space.volume.matrix, this.matrix, 'AbsTol', 1e-5);
			H = spm_vol('map.nii');
			this.verifyEqual(H.mat * [1 1 1 1]', this.matrix * [1 1 1 1]', 'AbsTol', 1e-5);
			this.verifyEqual(reshape(niftiread('map.nii'), 1, []), X);
		end

		function niftiTimeSeries (this)
			V = createVolume(this);
			V.dataSpace = ni.types.DataSpace.Scanner;
			X = single(randn(7, V.numNodes));
			save(ni.dataset.Dataset(series(7, 1.5), brainModel(V), X), "bold.nii.gz");

			D = ni.load.dataset("bold.nii.gz");
			this.verifyEqual(single(value(D.data)), X);
			this.verifyEqual(D.rows.step, 1.5, 'AbsTol', 1e-6);
			this.verifyEqual(reshape(niftiread('bold.nii.gz'), [], 7)', X);
		end

		function niftiMask (this)
			% Zeros are outside the mask in integer files, unless values are scaled
			V = createVolume(this);
			X = zeros(V.numVoxels);
			X(2:4,2:4,2:3) = 1;
			for type=["UINT8", "INT16", "FLOAT32"]
				for slope=[1 0.5]
					N = nifti;
					N.dat = file_array(char(type + slope * 10 + ".nii"), size(X), char(type), 0, slope, 0);
					N.mat = this.matrix;
					N.mat_intent = 'MNI152';
					create(N);
					N.dat(:,:,:) = X;
					expected = X(:)' > 0 | type == "FLOAT32" | slope ~= 1;
					this.verifyEqual(ni.load.dataset(string(N.dat.fname)).mask, expected);
				end
			end
		end

		function niftiUnits (this)
			H = ni.image.nifti.NiftiHeader;
			intent = H.intent.code;
			H.spatialUnits = ni.image.nifti.SpatialUnits.Millimeters;
			H.temporalUnits = ni.image.nifti.TemporalUnits.Milliseconds;
			this.verifyEqual(H.spatialUnits, ni.image.nifti.SpatialUnits.Millimeters);
			this.verifyEqual(H.temporalUnits, ni.image.nifti.TemporalUnits.Milliseconds);
			this.verifyEqual(H.intent.code, intent);
		end

		function giftiMaps (this)
			% Nodes without data are NaN in the file
			node = [1:50, 61:100];
			X = randn(2, length(node));
			rows = ni.types.dimensions.Maps(["one", "two"]);
			save(ni.dataset.Dataset(rows, surfaceSpace(100, node, "CortexRight"), X), "map.func.gii");

			G = gifti('map.func.gii');
			this.verifyEqual(double(G.cdata(node,:)), X', 'AbsTol', 1e-6);
			this.verifyTrue(all(isnan(G.cdata(51:60,:)), 'all'));
			D = ni.load.dataset("map.func.gii");
			this.verifyEqual(double(D.data(:,node)), X, 'AbsTol', 1e-6);
			this.verifyEqual([D.rows.map.name], ["one", "two"]);
			this.verifyEqual(D.space.structure.brainStructure, ni.types.BrainStructure.CortexRight);
		end

		function giftiSurface (this)
			mesh = createMesh();
			save(mesh, "left.surf.gii");
			G = gifti('left.surf.gii');
			this.verifyEqual(double(G.vertices), mesh.node, 'AbsTol', 1e-5);
			this.verifyEqual(double(G.faces), double(mesh.triangle));
		end

		function ciftiMaps (this)
			% A surface with missing nodes and a volume
			space = grayordinates(this);
			X = single(randn(2, space.dim));
			save(ni.dataset.Dataset(ni.types.dimensions.Maps(["one", "two"]), space, X), "map.dscalar.nii");

			D = ni.load.dataset("map.dscalar.nii");
			this.verifyEqual(single(value(D.data)), X);
			this.verifyEqual([D.rows.map.name], ["one", "two"]);
			verifySpace(this, D.space, space);
			this.verifyEqual(squeeze(niftiread('map.dscalar.nii')), X);
		end

		function ciftiTimeSeries (this)
			space = grayordinates(this);
			X = single(randn(5, space.dim));
			save(ni.dataset.Dataset(series(5, 0.8), space, X), "bold.dtseries.nii");

			D = ni.load.dataset("bold.dtseries.nii");
			this.verifyEqual(single(value(D.data)), X);
			this.verifyEqual(D.rows.step, 0.8, 'AbsTol', 1e-6);
			verifySpace(this, D.space, space);
		end

		function ciftiLabels (this)
			space = grayordinates(this);
			X = randi([0 2], 1, space.dim);
			rows = ni.types.dimensions.Labels("areas");
			rows.map.label = ni.types.Label(0:2, ["none", "V1", "V2"]);
			save(ni.dataset.Dataset(rows, space, X), "areas.dlabel.nii");

			D = ni.load.dataset("areas.dlabel.nii");
			this.verifyEqual(double(value(D.data)), X);
			this.verifyEqual([D.rows.map.label.name], ["none", "V1", "V2"]);
			this.verifyEqual([D.rows.map.label.key], 0:2);
		end

		function ciftiParcels (this)
			% Two parcels of the same surface, one of the other surface and of
			% the volume
			parcel = ni.types.structures.Parcel(["p1", "p2", "p3"], 100);
			volume = createVolume(this);
			volume.dataSpace = ni.types.DataSpace.MNI152NLin6Asym;
			[parcel(1:2).brainStructure] = deal(ni.types.BrainStructure.CortexLeft);
			parcel(3).brainStructure = ni.types.BrainStructure.CortexRight;
			parcel(1).nodeList = 1:10;
			parcel(2).nodeList = 21:40;
			parcel(3).nodeList = 5:9;
			parcel(3).voxelList = 21:25;
			space = ni.types.dimensions.Parcels(parcel);
			space.volume = volume;
			X = single([1 2 3]);
			save(ni.dataset.Dataset(ni.types.dimensions.Maps("map"), space, X), "map.pscalar.nii");

			D = ni.load.dataset("map.pscalar.nii");
			this.verifyEqual(single(value(D.data)), X);
			this.verifyEqual([D.space.parcel.name], ["p1", "p2", "p3"]);
			this.verifyEqual({D.space.parcel.nodeList}, {1:10, 21:40, 5:9});
			this.verifyEqual(D.space.parcel(3).voxelList, 21:25);
			this.verifyEqual([D.space.parcel.brainStructure], [parcel.brainStructure]);
			this.verifyEqual([D.space.parcel.numNodes], [100 100 100]);
			this.verifyEqual(D.parcel("p2"), [false true false]);
		end
	end

	methods (Access = private)
		function V = createVolume (this)
			V = ni.space.volume.Volume([9 8 7]);
			V.matrix = this.matrix;
		end

		function space = grayordinates (this)
			space = surfaceSpace(100, [1:50, 61:100], "CortexLeft");
			volume = createVolume(this);
			volume.dataSpace = ni.types.DataSpace.MNI152NLin6Asym;
			space.volume = volume;
			voxels = ni.types.structures.VoxelSet;
			voxels.brainStructure = ni.types.BrainStructure.ThalamusLeft;
			voxels.voxelList = 101:140;
			space.structure = [space.structure, voxels];
		end

		function verifySpace (this, actual, expected)
			this.verifyEqual([actual.structure.brainStructure], [expected.structure.brainStructure]);
			this.verifyEqual(actual.structure(1).nodeList, expected.structure(1).nodeList);
			this.verifyEqual(actual.structure(2).voxelList, expected.structure(2).voxelList);
			this.verifyEqual(actual.volume.matrix, expected.volume.matrix, 'AbsTol', 1e-5);
		end
	end
end

function rows = series (numPoints, step)
	rows = ni.types.dimensions.Series(numPoints);
	rows.step = step;
end

function space = surfaceSpace (numNodes, nodeList, brainStructure)
	space = ni.types.dimensions.BrainModel;
	space.structure = ni.types.structures.NodeSet(numNodes);
	space.structure.brainStructure = ni.types.BrainStructure.(brainStructure);
	space.structure.nodeList = nodeList;
end

function mesh = createMesh
	[x, y, z] = sphere(12);
	node = unique(round(50 * [x(:), y(:), z(:)], 6), 'rows');
	mesh = ni.space.surface.Mesh(node, convhull(node));
	mesh.brainStructure = ni.types.BrainStructure.CortexLeft;
end
