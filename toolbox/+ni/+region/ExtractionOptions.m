classdef ExtractionOptions < mixin.serializable
	properties (Access = public)
		partialVolumeThreshold(1,1)	double {mustBeGreaterThanOrEqual(partialVolumeThreshold,0), mustBeLessThanOrEqual(partialVolumeThreshold,1)} = 0.5
		applyTargetMask(1,1)		logical = false
	end
	
	methods
		function this = ExtractionOptions (arg)
			arguments
				arg.?ni.region.ExtractionOptions
			end

			fn = fieldnames(arg);
			for i=1:length(fn)
				this.(fn{i}) = arg.(fn{i});
			end
		end
	end
end
