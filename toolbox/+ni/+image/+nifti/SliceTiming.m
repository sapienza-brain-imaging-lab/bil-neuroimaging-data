classdef (HandleCompatible) SliceTiming
	properties (Access = public)
		dimensionType(1,3)	ni.image.nifti.VolumeDirection = [0 0 0]
		% Rectangular scan multi-slice EPI: freq_dim = 1  phase_dim = 2  slice_dim = 3  (or some permutation)
		% Spiral scan multi-slice EPI: freq_dim = phase_dim = 0  slice_dim = 3
		
		repetitionTime(1,1)	double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		sliceDuration(1,1)	double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		sliceOrder(1,1)		ni.image.nifti.SliceOrder = 0
		firstSlice(1,1)		double {mustBeInteger, mustBeNonnegative} = 0
		lastSlice(1,1)		double {mustBeInteger, mustBeNonnegative} = 0
	end
end

