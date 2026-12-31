classdef GeometricType < double
	enumeration
		Unknown        (0)
		Reconstruction (1)
		Anatomical     (2)
		GrayWhite      (3)
		White          (3)
		MidThickness   (4)
		Pial           (5)
		Inflated       (6)
		VeryInflated   (7)
		FullyInflated  (8)
		Spherical      (9)
		SemiSpherical (10)
		Ellipsoid     (11)
		Flat          (12)
		Hull          (13)
	end

	methods (Static)
		function space = get (str)
			if ~nargin || isempty(str)
				space = ni.space.surface.GeometricType.Unknown;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				try
					space = ni.space.surface.GeometricType(str);
				catch
					warning('Invalid surface geometrical type specification.');
					space = ni.space.surface.GeometricType.Unknown;
				end
			elseif isa(str, 'ni.space.surface.GeometricType')
				space = str;
			else
				warning('Invalid surface geometrical type specification.');
				space = ni.space.surface.GeometricType.Unknown;
			end
		end
	end

	methods
		function flag = isFiducial (S)
			flag = S > ni.space.surface.GeometricType.Unknown & S < ni.space.surface.GeometricType.Inflated;
		end
	end
end
