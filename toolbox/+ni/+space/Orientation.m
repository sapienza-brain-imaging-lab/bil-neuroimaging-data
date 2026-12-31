classdef (HandleCompatible) Orientation
	properties (Access = public, Dependent, AbortSet)
		azimuth(1,1)		double {mustBeReal, mustBeGreaterThanOrEqual(azimuth,-180), mustBeLessThan(azimuth,360)}
		latitude(1,1)		double {mustBeReal, mustBeGreaterThanOrEqual(latitude,-90), mustBeLessThanOrEqual(latitude,90)}
		roll(1,1)			double {mustBeReal, mustBeGreaterThanOrEqual(roll,-180), mustBeLessThan(roll,360)}
	end
	
	properties (GetAccess = public, SetAccess = private, Dependent, AbortSet)
		xdir(1,3)			double {mustBeReal, mustBeFinite}
	end
	
	properties (Access = public, Dependent, AbortSet)
		ydir(1,3)			double {mustBeReal, mustBeFinite}
		normal(1,3)			double {mustBeReal, mustBeFinite}
		rotationMatrix(3,3)	double {mustBeReal, mustBeFinite}
		leftHanded(1,1)		logical
	end
	
	properties (Access = private)
		prAzimuth			= 0
		matrix				= eye(3)
	end
	
	methods
		function this = Orientation (direction, arg)
			arguments
				direction = []
				arg.?ni.space.Orientation
			end

			if ~isempty(direction)
				if isnumeric(direction)
					if numel(direction) == 2
						this.latitude = direction(2);
						this.azimuth = direction(1);
					elseif numel(direction) == 3
						this.normal = direction;
					else
						error('MATLAB:validation:IncompatibleSize', 'Invalid argument at position 1. Value must be a vector with 2 or 3 elements.');
					end
				else
					this.normal = normalFromDirectionString(direction);
				end
			end
			fn = fieldnames(arg);
			for i=1:length(fn)
				this.(fn{i}) = arg.(fn{i});
			end
		end
		
		function azimuth = get.azimuth (this)
			azimuth = atan2d(this.matrix(1,3), -this.matrix(2,3));
		end
		
		function this = set.azimuth (this, az)
			this.prAzimuth = az;
			this = setSpherical(this, az, this.latitude);
		end
		
		function latitude = get.latitude (this)
			latitude = atan2d(this.matrix(3,3), sqrt(this.matrix(1,3)^2+this.matrix(2,3)^2));
		end
		
		function this = set.latitude (this, el)
			this = setSpherical(this, this.prAzimuth, el);
		end
		
		function roll = get.roll (this)
			direction = -this.normal;
			up = this.ydir;
			worldUp = up_(direction);
			roll = -real(acosd(dot_(worldUp, up)));
			if sign(dot_(direction, cross_(worldUp, up))) <= 0
				roll = -roll;
			end
		end
		
		function this = set.roll (this, roll)
			this = setRoll(this, this.normal, roll);
		end
		
		function at = get.xdir (this)
			at = this.matrix(:,1)';
		end
		
		function at = get.ydir (this)
			at = this.matrix(:,2)';
		end
		
		function this = set.ydir (this, ydir)
			this = setUp(this, this.normal, normalize_(ydir));
		end
		
		function at = get.normal (this)
			at = this.matrix(:,3)';
		end
		
		function this = set.normal (this, normal)
			this = setRoll(this, normalize_(normal), this.roll);
		end
		
		function mat = get.rotationMatrix (this)
			mat = this.matrix;
		end
		
		function this = set.rotationMatrix (this, mat)
			this.leftHanded = det(mat) < 0;
			this = setUp(this, normalize_(mat(:,3)'), normalize_(mat(:,2)'));
		end
		
		function flag = get.leftHanded (this)
			flag = det(this.matrix) < 0;
		end
		
		function this = set.leftHanded (this, ~)
			this = flip(this);
		end
		
		function this = flip (this)
			this.matrix(:,1) = -this.matrix(:,1);
		end
	end
	
	methods (Access = private)
		function this = setSpherical (this, az, el)
			ce = cosd(el);
			this = setRoll(this, [sind(az)*ce, -cosd(az)*ce, sind(el)], this.roll);
		end

		function this = setRoll (this, normal, roll)
			cr	= cosd(roll);
			sr	= sind(roll);
			R	= [0 normal(3) -normal(2); 
				-normal(3) 0 normal(1); 
				normal(2) -normal(1) 0];
			R	= cr*eye(3) + (1-cr)*(normal'*normal) + sr*R;
			up	= normalize_(up_(-normal) * R);
			rgt = cross_(up, normal);
			if this.leftHanded
				rgt = -rgt;
			end
			this.matrix = [rgt; up; normal]';
		end
		
		function this = setUp (this, normal, up)
			up = up * (eye(3) - normal' * normal);
			rgt = cross(up, normal);
			if this.leftHanded
				rgt = -rgt;
			end
			this.matrix = [rgt; up; normal]';
		end
	end
end

function up = up_ (direction)
	if all(direction(1:2) == 0)	% If normal is parallel to z
		worldUp = [0 1 0];		% standard Roll is y-axis CameraUpVector
	else						% otherwise
		worldUp = [0 0 1];		% standard Roll is z-axis CameraUpVector
	end
	up = worldUp * (eye(3) - direction' * direction);
	up = normalize_(up);
end

function v = normalize_ (v)
	v = v ./ sqrt(sum(v.^2, 2));
end

function c = cross_ (a, b)
	c = [a(2)*b(3) - a(3)*b(2), a(3)*b(1) - a(1)*b(3), a(1)*b(2) - a(2)*b(1)];
end

function c = dot_ (a, b)
	c = sum(a .* b, 2);
end

function direction = normalFromDirectionString (direction)
	arguments
		direction(1,1)	string {mustBeMember(direction,["x","y","z"])}
	end

	switch direction
		case "x"
			direction = [1  0 0];
		case "y"
			direction = [0 -1 0];
		case "z"
			direction = [0  0 1];
	end
end