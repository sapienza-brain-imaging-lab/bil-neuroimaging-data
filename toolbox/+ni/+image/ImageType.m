classdef ImageType < double
	enumeration
		Volume			(1)
		Pointset		(2)
		Triangulation	(4)
		Surface			(6)
		SurfaceData		(8)
		Parcels			(16)
		Map				(32)
		TimeSeries		(64)
		Labels			(128)
		Connectivity	(256)
	end
		
	methods (Static)
		function imageType = get (str)
			if ~nargin || isempty(str)
				imageType = ni.image.ImageType.None;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				imageType = ni.image.ImageType(str);
			elseif isa(str, 'ni.image.ImageType')
				imageType = str;
			else
				warning('Invalid image type specification: defaulting to None.');
				imageType = ni.image.ImageType.None;
			end
		end
	end
	
	methods
		function flag = contains (this, requestedTypes)
			flag = any(ismember(this, ni.image.ImageType.get(requestedTypes)));
		end
		
		function flag = hasVolumes (this)
			flag = any(this == ni.image.ImageType.Volume);
		end
		
		function flag = hasPointset (this)
			flag = any(this == ni.image.ImageType.Pointset);
		end
		
		function flag = hasTriangulation (this)
			flag = any(this == ni.image.ImageType.Triangulation);
		end
		
		function flag = hasSurface (this)
			flag = any(this == ni.image.ImageType.Surface);
		end
		
		function flag = hasSurfaceData (this)
			flag = any(this == ni.image.ImageType.SurfaceData);
		end
		
		function flag = hasParcels (this)
			flag = any(this == ni.image.ImageType.Parcels);
		end
		
		function flag = hasDataset (this)
			flag = any(this >= 32);
		end
		
		function flag = hasMap (this)
			flag = any(this == ni.image.ImageType.Map);
		end
		
		function flag = hasTimeSeries (this)
			flag = any(this == ni.image.ImageType.TimeSeries);
		end
		
		function flag = hasLabels (this)
			flag = any(this == ni.image.ImageType.Labels);
		end
		
		function flag = hasConnectivity (this)
			flag = any(this == ni.image.ImageType.Connectivity);
		end
	end
end
