classdef CiftiExtension < ni.image.nifti.extensions.NiftiExtension
	properties (GetAccess = public, SetAccess = private)
		version(1,1)	string = "2"
	end
	
	properties (Access = public)
		metadata(1,1)	ni.types.Metadata
		dimension(1,:)	ni.types.dimensions.Dimension
	end
	
	methods (Access = public)
		function this = CiftiExtension
			this = this@ni.image.nifti.extensions.NiftiExtension(32);
			this.code = "CIFTI";
		end
	end
	
	methods (Access = protected)
		function this = onLoad (this, inputStream, esize)
			% As the size is in bytes, not in characters
			str = native2unicode(read(inputStream, 'uint8', esize), 'UTF-8');
			xml = io.serialization.XmlDecoder.decode(str);
			if xml.Name ~= "CIFTI"
				error('cifti:version', 'The CIFTI extension does not contain a CIFTI element.');
			end
			this.version = getAttribute(xml, "Version", DataType="string");
			if all(this.version ~= ["2", "2.0"])
				warning('cifti:version', 'Only CIFTI-2 version of the CIFTI standard is supported.');
			end
			xml = getChildren(xml, "Matrix", "scalar");
			this.metadata = ni.types.Metadata.decode(xml);
			this.dimension = ni.types.dimensions.Dimension.decode(xml);
		end
		
		function buffer = onSave (this)
			X = struct;
			X.Version_XmlAttribute = 2;
			[name, val] = encode(this.metadata);
			if ~isempty(val)
				X.Matrix.(name) = val;
			end
			X.Matrix.MatrixIndicesMap = encode(this.dimension);
			buffer = unicode2native(char(xmlencode(X, RootName='CIFTI')), 'UTF-8');
		end
	end
end


