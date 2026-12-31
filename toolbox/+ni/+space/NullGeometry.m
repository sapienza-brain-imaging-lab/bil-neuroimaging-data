classdef (HandleCompatible) NullGeometry < ni.space.Geometry
	properties (Access = private)
		location
	end
	
	methods
		function this = NullGeometry (location)
			arguments
				location(:,3)		double {mustBeReal}
			end
			
			this = this@ni.space.Geometry(size(location,1));
			this.location = location;
		end
	end
	
	methods (Access = protected)
		function x = getComparable (this)
			x = [ getComparable@ni.space.Geometry(this), ...
				cellfun(@(x)sum(x * [1; 10; 100]), {this.location})'];
		end
		
		function mm = computeLocation (this, idx)
			mm = this.location(idx,:);
		end
	end
end

