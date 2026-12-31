classdef VolumeTest < matlab.unittest.TestCase
	%VOLUMETEST Test smoothing and neighbors in volumes

	methods (Test)
		function compareVolumes (this)
			% Rounding errors do not make a different space
			V = ni.space.volume.Volume([10 10 8]);
			W = V;
			W.matrix(3,4) = W.matrix(3,4) + 1e-14;
			this.verifyTrue(V == W);
			this.verifyTrue(isequal(brainModel(V), brainModel(W)));
			for size = [1.71875 0.859375 2.4 0.8203125]
				V.matrix(1,1) = size;
				W.matrix(1,1) = size - 1e-15;
				this.verifyTrue(V == W);
			end
			W.matrix(3,4) = W.matrix(3,4) + 1e-3;
			this.verifyFalse(V == W);
			this.verifyFalse(ni.space.volume.Subvolume(V, 1:5) == ni.space.volume.Subvolume(V, 2:6));
			this.verifyTrue(ni.space.volume.Subvolume(V, 1:5) == ni.space.volume.Subvolume(V, 1:5));
		end

		function smoothConstant (this)
			% A constant signal does not change near the borders of the mask
			data = NaN(20, 20, 20);
			data(6:15,6:15,6:15) = 100;
			smoothed = smooth(ni.space.volume.Volume([20 20 20]), data(:)', 6);
			this.verifyEqual(smoothed(:), data(:), 'AbsTol', 1e-6);
		end

		function smoothZeros (this)
			% Zeros are values: only what is outside the mask is left out
			[x, y, z] = ndgrid(1:16);
			ball = double((x-8).^2 + (y-8).^2 + (z-8).^2 < 16);
			space = brainModel(ni.space.volume.Volume([16 16 16]));
			D = ni.dataset.Dataset(ni.types.dimensions.Maps("ball"), space, ball(:)');
			smoothed = value(smooth(D, 6).data);
			this.verifyTrue(all(isfinite(smoothed)));
			this.verifyLessThan(max(smoothed(ball == 1)), 1);
			this.verifyGreaterThan(max(smoothed(ball == 0)), 0);

			% Values outside the mask do not spread inside
			D.mask = ball(:)' == 1;
			expected = ball(:)';
			expected(expected == 0) = NaN;
			this.verifyEqual(value(smooth(D, 6).data), expected, 'AbsTol', 1e-6);
			dat = smooth(maps(D).map, 6);
			this.verifyEqual(dat(:)', expected, 'AbsTol', 1e-6);

			% In integer data, zeros are outside the mask
			D = ni.dataset.Dataset(ni.types.dimensions.Maps("ball"), space, int16(100 * ball(:)'));
			this.verifyEqual(value(smooth(D, 6).data), int16(100 * ball(:)'));
		end

		function oppositeBorders (this)
			% The last voxel of a row is not close to the first of the next
			volume = ni.space.volume.Volume([9 8 7]);
			index = sub2ind([9 8 7], [9 1], [2 3], [3 3]);
			this.verifyEqual(double(clusterize(subvolume(volume, index), [1 1])), [1 2]);
			this.verifyFalse(isEdge(volume, index));
		end
	end
end
