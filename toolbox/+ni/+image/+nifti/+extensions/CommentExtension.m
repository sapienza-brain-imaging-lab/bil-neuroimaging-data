classdef CommentExtension < ni.image.nifti.extensions.NiftiExtension
	properties (Access = public)
		comment(1,1)	string
	end
	
	methods (Access = public)
		function this = CommentExtension
			this = this@ni.image.nifti.extensions.NiftiExtension(6);
			this.code = "COMMENT";
		end
	end
	
	methods (Access = protected)
		function this = onLoad (this, inputStream, esize)
			this.comment = read(inputStream, 'char', esize);
		end
		
		function buffer = onSave (this)
			buffer = char(this.comment);
		end
	end
end
