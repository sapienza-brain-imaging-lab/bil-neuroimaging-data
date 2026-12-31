classdef SummaryOptions < mixin.serializable
	properties (Access = public, Dependent)
		summaryFcn(1,1)				string
		numComponents(1,1)			double {mustBeInteger, mustBePositive}
	end
	
	properties (Access = ?io.serializer)
		prSummaryFcn			= "eigen"
		prNumComponents			= 1
	end
	
	methods
		function this = SummaryOptions (arg)
			arguments
				arg.summaryFcn(1,1)		string = "eigen"
				arg.numComponents(1,1)	double {mustBeInteger, mustBePositive} = 1
			end
			
			this = setSummaryFcn(this, arg.summaryFcn, arg.numComponents);
		end
			
		function summaryFcn = get.summaryFcn (this)
			summaryFcn = this.prSummaryFcn;
		end
		
		function this = set.summaryFcn (this, summaryFcn)
			this = setSummaryFcn(this, summaryFcn, this.prNumComponents);
		end
		
		function numComponents = get.numComponents (this)
			numComponents = this.prNumComponents;
		end
		
		function this = set.numComponents (this, numComponents)
			if this.prSummaryFcn == "eigen"
				this.prNumComponents = numComponents;
			else
				error("ni:region:numcomponents", "You cannot set the numComponents property unless summaryFcn is 'eigen'.");
			end
		end
		
		function [summarySignal, varargout] = summarize (this, rawSignal, weight)
			arguments
				this(1,1)		ni.region.SummaryOptions
				rawSignal(:,:)	double
				weight(1,:)		double = []
			end

			[m, n] = size(rawSignal);
			if nargout > 1
				varargout{1} = [];
			end
			switch this.summaryFcn
				
				case "mean"
					summarySignal = mean(rawSignal, 2);
					
				case "wtmean"
					if length(weight) == n
						summarySignal = sum(rawSignal .* (weight ./ sum(weight)), 2);
					else
						summarySignal = mean(rawSignal, 2);
					end

				case "median"
					summarySignal = median(rawSignal, 2);
					
				case "eigen"
					% code taken from spm_regions.m
					% Karl Friston
					% $Id: spm_regions.m 192 2005-06-23 13:55:27Z karl $
					
					% compute regional response in terms of first eigenvariate
					if n > 0
						ncomp = min(this.numComponents, n);
						if m > n
							[~,S,v] = svd(rawSignal' * rawSignal);
							S       = diag(S);
							s       = S(1:ncomp)';
							v       = v(:,1:ncomp);
							u       = (rawSignal * v) ./ sqrt(s);
						else
							[~,S,u] = svd(rawSignal * rawSignal');
							S       = diag(S);
							s       = S(1:ncomp)';
							u       = u(:,1:ncomp);
							v       = (rawSignal' * u) ./ sqrt(s);
						end
						d   = sign(sum(v));
						u   = u .* d;
						summarySignal = u .* sqrt(s/n);
						if nargout > 1
							varargout{1} = v .* d;
						end
					else
						summarySignal = NaN(m,1);
					end
			end
		end
	end

	methods (Access = private)
		function this = setSummaryFcn (this, summaryFcn, numComponents)
			switch summaryFcn
				case {"mean","wtmean","median"}
					this.prSummaryFcn = summaryFcn;
					this.prNumComponents = 1;
				case "eigen"
					this.prSummaryFcn = summaryFcn;
					this.prNumComponents = numComponents;
				otherwise
					if startsWith(summaryFcn, "eigen")
						numComps = double(extractAfter(summaryFcn, "eigen"));
						if ~isnan(numComps)
							this.prSummaryFcn = "eigen";
							this.prNumComponents = numComps;
							return;
						end
					end
					mustBeMember(summaryFcn, ["mean","wtmean","median","eigen"]);
			end
		end
	end

	properties (Access = private, Constant)
		customizeEncoding = @customizeEncoding
	end
end

function customizeEncoding (classInfo)
	classInfo.Property("summaryFcn").Enabled = false;
	classInfo.Property("numComponents").Enabled = false;
	classInfo.Property("prSummaryFcn").SerializedName = "summaryFcn";
	classInfo.Property("prSummaryFcn").Optional = false;
	classInfo.Property("prNumComponents").SerializedName = "numComponents";
end