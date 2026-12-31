classdef Slice
	properties (GetAccess = public, SetAccess = private, Dependent)
		name
	end
	
	properties (Access = public)
		location(1,3)	double {mustBeReal, mustBeFinite} = [0 0 0]
		orientation		= "z"
		resolution(1,1)	double {mustBeReal, mustBeFinite, mustBePositive} = 1
	end

	methods
		function this = Slice (slice, arg)
			arguments
				slice	ni.space.volume.Slice {mustBeScalarOrEmpty} = ni.space.volume.Slice.empty
				arg.?ni.space.volume.Slice
			end
			
			if ~isempty(slice)
				this = slice;
			end
			fn = fieldnames(arg);
			for i=1:length(fn)
				this.(fn{i}) = arg.(fn{i});
			end
		end

		function name = get.name (this)
			if isnumeric(this.orientation)
				name = "Oblique slice";
			else
				switch this.orientation
					case "x"
						name = "Sagittal slice";
					case "y"
						name = "Coronal slice";
					case "z"
						name = "Transverse slice";
				end
			end
		end

		function this = set.orientation (this, orientation)
			if isnumeric(orientation)
				this.orientation = directionVector(orientation);
			else
				this.orientation = directionString(orientation);
			end
		end

		function V = apply (this, volume)
			arguments
				this(1,1)		ni.space.volume.Slice
				volume(1,:)		ni.space.volume.Volume
			end

			if isempty(volume)
				V = ni.space.volume.Volume([64, 64, 1]);
				return;
			end

			if isstring(this.orientation)
				direction = normalFromDirectionString(volume(1), this.orientation);
			else
				direction = this.orientation;
			end
			
			bbox	= zeros(2,2,length(volume));
			plane	= ni.space.Plane("origin", this.location, "normal", direction);
			for i=1:length(volume)
				[l1,l2]		= boundingLines(volume(i));
				border		= project(plane, intersections(plane, l1, l2)); 
				if ~isempty(border)
					bbox(:,:,i)	= [min(border); max(border)];
				end
			end
			bbox	= [min(bbox(1,:,:),[],3); max(bbox(2,:,:),[],3)];
			res		= this.resolution;
			numVox	= ceil(diff(bbox)/res);
			numVox	= max(numVox,2);
			orig	= plane2world(plane, [bbox(1,:)-res/2, -1]);
			mat		= [plane.rotationMatrix * diag([res, res, 1]), orig'; 0, 0, 0, 1];

			V		 = ni.space.volume.Volume([numVox, 1]);
			V.matrix = mat;
		end
	end
end

function direction = directionVector (direction)
	arguments
		direction(1,:)	double {mustBeReal, mustBeFinite}
	end
	
	if length(direction) == 2
		O = ni.space.Orientation;
		O.latitude = direction(2);
		O.azimuth = direction(1);
		direction = O.normal;
	elseif length(direction) == 3
		direction = normalize_(direction);
	else
		error('MATLAB:validation:IncompatibleSize', 'Invalid argument at position 1. Value must be a vector with 3 elements.');
	end

	j = find(direction ~= 0);
	if isequal(j, 1)
		direction = "x";
	elseif isequal(j, 2)
		direction = "y";
	elseif isequal(j, 3)
		direction = "z";
	end
end

function direction = directionString (direction)
	arguments
		direction(1,1)	string {mustBeMember(direction,["x","sagittal","y","coronal","z","transverse","c","r","s"])}
	end

	switch direction
		case "sagittal"
			direction = "x";
		case "coronal"
			direction = "y";
		case "transverse"
			direction = "z";
	end
end

function orientation = normalFromDirectionString (volume, orientation)
	switch orientation
		case "x"
			orientation = [1 0 0];
		case "y"
			orientation = [0 -1 0];
		case "z"
			orientation = [0 0 1];
		case "c"
			orientation = normalize_(volume.internalMatrix(1:3,1)');
		case "r"
			orientation = normalize_(volume.internalMatrix(1:3,2)');
		case "s"
			orientation = normalize_(volume.internalMatrix(1:3,3)');
	end
end

function v = normalize_ (v)
	v = v ./ sqrt(sum(v.^2));
end
