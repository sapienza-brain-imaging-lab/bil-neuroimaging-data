classdef (HandleCompatible) DeformationField < ni.space.volume.VolumeTransform
	properties (GetAccess = public, SetAccess = immutable)
		finalSpace(1,1)			ni.space.volume.Volume
	end

	properties (Access = public, Dependent)
		deformation(:,:,:,3)	double {mustBeReal, mustBeFinite}
	end

	properties (Access = private)
		field
	end

	methods
		function this = DeformationField (finalSpace)
			this.finalSpace = finalSpace;
		end

		function field = get.deformation (this)
			field = this.field;
		end

		function this = set.deformation (this, field)
			siz = size(field);
			assert(isequal(siz(1:3), this.finalSpace.numVoxels), 'Matrix dimensions must agree.');
			this.field = field;
		end
	end

	methods (Access = protected)
		function coord = applyTransform2Coords (this, coord, factor)
			displacement = interpolate(this, coord);
			coord = coord + displacement * factor;
		end

		function xyz = interpolate (this, coord)
			xyz = applyInverse(this.finalSpace, coord);
			x = interpn(this.field(:,:,:,1), xyz(:,1), xyz(:,2), xyz(:,3), 'linear', NaN);
			y = interpn(this.field(:,:,:,2), xyz(:,1), xyz(:,2), xyz(:,3), 'linear', NaN);
			z = interpn(this.field(:,:,:,3), xyz(:,1), xyz(:,2), xyz(:,3), 'linear', NaN);
			xyz = [x,y,z];
		end
	end
end
