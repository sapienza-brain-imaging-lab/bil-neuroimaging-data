classdef ClusterizationOptions
	properties (Access = public)
		threshold(1,1)					double {mustBeReal} = -Inf
		minClusterExtent(1,1)			double {mustBeInteger, mustBeNonnegative} = 0
		minPeakDistance(1,1)		double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		minBasinSize(1,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		minBasinDepth(1,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		minBasinVolume(1,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
	end
	
	methods
		function this = ClusterizationOptions (arg)
			arguments
				arg.minClusterExtent(1,1)			double {mustBeInteger, mustBeNonnegative} = 0
				arg.minPeakDistance(1,1)		double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
				arg.minBasinSize(1,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
				arg.minBasinDepth(1,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
				arg.minBasinVolume(1,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
			end
			
			this.minClusterExtent		= arg.minClusterExtent;
			this.minPeakDistance	= arg.minPeakDistance;
			this.minBasinSize			= arg.minBasinSize;
			this.minBasinDepth			= arg.minBasinDepth;
			this.minBasinVolume			= arg.minBasinVolume;
		end
	end
end
