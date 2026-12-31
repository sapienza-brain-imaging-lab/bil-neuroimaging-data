classdef (HandleCompatible) Plane < ni.space.Orientation
	properties (Access = public, AbortSet)
		origin(1,3)		double {mustBeReal, mustBeFinite} = [0 0 0]
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent)
		transform
	end
	
	methods
		function this = Plane (direction, arg)
			arguments
				direction = []
				arg.?ni.space.Plane
			end

			this = this@ni.space.Orientation(direction);
			fn = fieldnames(arg);
			for i=1:length(fn)
				this.(fn{i}) = arg.(fn{i});
			end
		end
		
		function mat = get.transform (this)
			mat = [this.rotationMatrix, this.origin'; 0, 0, 0, 1];
		end
		
		function d = pointDistance (this, point)
			arguments
				this(1,:)	ni.space.Plane
				point(:,3)	double {mustBeReal, mustBeFinite}
			end
			
			n = length(this);
			d = zeros(size(point,1), n);
			for i=1:n
				d(:,i) = dot_(point - this(i).origin, this(i).normal);
			end
		end
		
		function point = intersections (this, lineStart, lineEnd)
			arguments
				this(1,1)		ni.space.Plane
				lineStart(:,3)	double {mustBeReal, mustBeFinite}
				lineEnd(:,3)	double {mustBeReal, mustBeFinite}
			end
			
			assert(size(lineStart,1) == size(lineEnd,1), 'Matrix dimensions must agree.');

			planeNormal		= this.normal;
			lineDirection	= lineEnd - lineStart;
			parallel		= abs(dot_(planeNormal, lineDirection)) < 1e-14;
			relativePos		= dot_(planeNormal, this.origin - lineStart) ./ dot_(planeNormal, lineDirection);
			point			= lineStart + relativePos .* lineDirection;
			point			= point(~parallel & relativePos >= 0 & relativePos <= 1, :);
		end
		
		function xyz = project (this, point)
			arguments
				this(1,1)	ni.space.Plane
				point(:,3)	double {mustBeReal, mustBeFinite}
			end
			
			point(:,4) = 1;
			xyz = point / this.transform';
			xyz = xyz(:,1:2);
		end
		
		function xyz = plane2world (this, point)
			arguments
				this(1,1)	ni.space.Plane
				point(:,:)	double {mustBeReal, mustBeFinite}
			end
			
			m = size(point,2);
			if m == 2
				point(:,3) = 0;
			elseif m ~= 3
				error('MATLAB:validation:IncompatibleSize', 'Invalid argument at position 2. Value must be a vector with 3 elements.');
			end
			point(:,4) = 1;
			xyz = point * this.transform(1:3,:)';
		end
	end
end

function c = dot_ (a, b)
	c = sum(a .* b, 2);
end
