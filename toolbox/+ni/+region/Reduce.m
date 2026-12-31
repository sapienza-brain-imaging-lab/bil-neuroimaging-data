classdef Reduce < ni.region.Region
	properties (Access = public)
		region(1,1)				ni.region.Region = ni.region.Sphere
		maxFeatures(1,1)		double {mustBeInteger, mustBeNonnegative} = 0
		maxPercentFeatures(1,1)	double {mustBeGreaterThanOrEqual(maxPercentFeatures,0), mustBeLessThanOrEqual(maxPercentFeatures,1)} = 1
		reduceMap				ni.dataset.Dataset {mustBeScalarOrEmpty} = ni.dataset.Dataset.empty
	end
	
	methods
		function this = Reduce (region, arg)
			arguments
				region(1,1)		ni.region.Region
				arg.?ni.region.Reduce
			end
			
			this.region = region;
			fn = fieldnames(arg);
			for i=1:length(fn)
				this.(fn{i}) = arg.(fn{i});
			end
		end
	end
	
	methods (Access = protected)
		function [weight, value] = applyRegion (this, space)
			[weight, value] = applyRegion(this.region, space);
			
			totalFeatures = sum(weight > 0);
			numFeatures = this.maxPercentFeatures * totalFeatures;
			if this.maxFeatures > 0
				numFeatures = min(this.maxFeatures, numFeatures);
			end
			numFeatures = min(totalFeatures, numFeatures);
			
			if isempty(this.reduceMap)
				crit = value;
			else
				[~, crit] = regionWeights(this.reduceMap, space);
			end
			crit(weight == 0) = -Inf;
			[~,j] = sort(-crit);
			weight(j((numFeatures+1):end)) = 0;
		end

		function space = defaultSpace (this)
			space = defaultSpace(this.region);
		end
	end
end