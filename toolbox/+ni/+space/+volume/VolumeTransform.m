classdef (Abstract, HandleCompatible) VolumeTransform < matlab.mixin.Heterogeneous
	properties (Access = public)
		initialDataSpace   ni.types.DataSpace = ni.types.DataSpace.Unknown
	end

	methods (Access = public, Static)
		function this = load (file)
			arguments
				file(1,1)	string {mustBeFile}
			end

			this = readAntTransform(file);
		end
	end

	methods (Access = public, Sealed)
		function coord = apply (this, coord, factor)
			arguments
				this(1,:)	ni.space.volume.VolumeTransform
				coord		= ni.space.volume.Volume.empty
				factor(1,1)	double {mustBeReal, mustBeNonnegative, mustBeLessThanOrEqual(factor, 1)} = 1
			end

			if isnumeric(coord)
				mustBeMatrix(coord);
				assert(size(coord,2) == 3, 'The second argument must contain an N-by-3 matrix of spatial coordinates.');
				mustBeReal(coord);
				mustBeFinite(coord);
			else
				mustBeA(coord, 'ni.space.volume.Volume');
				mustBeScalarOrEmpty(coord);
				if isempty(coord)
					isDeformation = strcmp(arrayfun(@class, this, UniformOutput=false), 'ni.space.volume.DeformationField');
					j = find(isDeformation, 1, "last");
					if isempty(j)
						coord = zeros(0,3);
					else
						coord = getLocation(this(j).finalSpace);
					end
				else
					coord = getLocation(coord);
				end
			end

			if factor > 0
				for i=length(this):-1:1
					coord = applyTransform2Coords(this(i), coord, factor);
				end
			end
		end
	end

	methods (Access = protected, Abstract)
		coord = applyTransform2Coords (this, coord, factor)
	end
end